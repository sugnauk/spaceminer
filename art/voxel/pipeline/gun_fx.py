"""Galaxy at Large GUN EFFECTS: every gun's own muzzle blast, round and hit,
frame by frame, built the way the ship explosions are (wreckage.py): solid
voxels coloured by how hot they still are. Drawn by
godot/src/onfoot/gun_fx.gd, which has their timing. Run from the repo root:

    python3 art/voxel/pipeline/gun_fx.py [guns...]

  vx_gfx_<gun>_m<0..4>   the muzzle blast, fired along +x, the muzzle BACK
                         voxels in from the model's tail
  vx_gfx_<gun>_r<0..>    the round in flight, flying +x, nose at the front.
                         Guns whose shot is a thing of its own (a saw, a grub,
                         a rocket: gun_shots.py) have none
  vx_gfx_<gun>_h<0..4>   the hit, the round coming in along +x, where it
                         struck in the middle (0..9 for the guns in BLASTS,
                         whose shots go off)
  vx_gfx_<gun>_mag       what you take out of it and put into it to reload
  gun_fx.json            where each gun's muzzle is when you hold it up

GUNS holds a recipe per gun: a ramp of eight colours from cold to white hot,
then the layers each effect is made of. No two guns share a recipe, and
tests_guns.gd fails if a gun has none.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import voxlib as V  # noqa: E402
from actions import fine  # noqa: E402
from wreckage import HEAT, STEPS, fbm, points, spread  # noqa: E402

BACK = 10                  # voxels behind the muzzle: room for vents and backblast
FRAMES = 5
BLASTS = {"goliath": 10, "launcher": 10, "sapper": 10, "cerberus": 10, "brood": 10, "energy": 8}   # frames of a hit that is a blast

RAMPS = {
    "fire": HEAT,
    "brass": ["smoke", "smoke_dark", "fire_red", "fire_deep", "fire_orange", "fire_yellow", "fire_white", "plasma"],
    "clean": ["vapour2", "vapour2", "ember", "fire_orange", "fire_yellow", "fire_yellow", "fire_white", "plasma"],
    "soot": ["smoke_dark", "smoke_dark", "smoke", "fire_dark", "fire_red", "fire_deep", "fire_orange", "fire_yellow"],
    "royal": ["vapour2", "neon_amber2", "oru_glow2", "oru_glow2", "neon_amber", "neon_amber", "oru_glow", "fire_white"],
    "jade": ["vapour2", "concord_halo", "concord_halo", "teal_glow_dim", "concord_ring", "concord_ring", "concord_ring", "jet_white"],
    "olive": ["vapour2", "rust_halo", "rust_halo", "green_glow_dim", "rust_ring", "rust_ring", "rust_ring", "jet_white"],
    "acid": ["atlas_green", "rust_halo", "rust_halo", "green_glow_dim", "green_glow_dim", "rust_ring", "rust_ring", "fire_white"],
    "blood": ["fire_dark", "vharr_halo", "neon_red2", "neon_red2", "red_glow_dim", "neon_red", "vharr_ring", "fire_white"],
    "violet": ["umbra_black", "umbra_black", "umbra_violet", "umbra_violet", "umbra_violet", "neon_violet", "neon_violet", "umbra_seam"],
    "night": ["umbra_black", "umbra_black", "umbra_black", "umbra_violet", "umbra_violet", "jet_dark", "umbra_violet", "neon_violet"],
    "arc": ["jet_dark", "neon_cyan2", "neon_cyan2", "cyan_dim", "neon_cyan", "neon_cyan", "neon_cyan", "jet_white"],
    "torch": ["jet_dark", "jet_deep", "jet_deep", "jet_blue", "jet_blue", "jet_pale", "jet_white", "jet_white"],
    "frost": ["vapour2", "vapour2", "vapour", "vapour", "jet_pale", "rock_ice", "jet_pale", "jet_white"],
    "gas": ["vapour2", "vapour2", "vapour2", "vapour2", "vapour", "vapour", "vapour", "jet_white"],
    "pearl": ["vapour2", "vapour2", "oru_glow2", "vapour2", "oru_glow2", "oru_glow", "vapour", "fire_white"],
    "prism": ["vapour2", "neon_violet", "neon_violet", "neon_pink", "neon_pink", "oru_glow", "neon_cyan", "jet_white"],
    "steel": ["smoke", "smoke_dark", "vapour2", "vapour2", "fire_orange", "fire_yellow", "fire_white", "plasma"],
}


# What each gun is loaded with: kind, colours (body, edge, what shows).
LOADS = {
    "pistol": ("box", 5, "gunmetal", "war_red2", "brass"), "revolver": ("ring", 6, "gunmetal2", "steel", "brass"),
    "smg": ("box", 11, "steel", "gunmetal2", "brass"), "rifle": ("curve", 10, "gunmetal", "war_red2", "brass"),
    "gravedigger": ("round", 2, "brass", "copper", "ivory"),
    "oathkeeper": ("box", 6, "atlas_green2", "atlas_cream", "brass"), "rampart": ("box", 9, "atlas_green", "atlas_cream", "brass"),
    "longbow": ("cell", 9, "atlas_green2", "bare_metal", "green_glow"), "avalanche": ("drum", 9, "atlas_green", "atlas_cream", "war_red"),
    "goliath": ("shell", 13, "olive2", "hazard", "brass"),
    "shotgun": ("round", 3, "war_red", "brass", "war_red2"), "stubhorn": ("round", 3, "copper", "brass", "rust2"),
    "rivetdog": ("box", 9, "hazard", "rust2", "bare_metal"), "cinderjaw": ("tank", 12, "war_red2", "rusty", "hazard"),
    "flywheel": ("disc", 9, "bare_metal", "steel", "war_red2"),
    "spitter": ("sac", 5, "green_glow_dim", "umbra_black", "green_glow"), "gazer": ("sac", 5, "green_glow_dim", "ivory2", "green_glow"),
    "ribcage": ("spine", 9, "ivory2", "ivory", "red_glow_dim"), "brood": ("sac", 7, "ivory2", "umbra_black", "green_glow"),
    "maw": ("sac", 6, "red_glow_dim", "umbra_black", "red_glow"),
    "highroller": ("ring", 6, "gold2", "gold", "ivory"), "sixkings": ("ring", 7, "gold", "gold2", "neon_red"),
    "jadefang": ("curve", 10, "teal2", "gold", "teal_glow"), "longodds": ("box", 5, "gold2", "ivory", "brass"),
    "dragonmouth": ("tank", 9, "umbra_black", "gold", "fire_orange"),
    "whisper": ("box", 6, "umbra_black", "umbra_violet", "umbra_seam"), "shroud": ("box", 13, "umbra_black", "umbra_violet", "neon_violet"),
    "hex": ("cell", 7, "umbra_black", "umbra_violet", "umbra_seam"), "harrow": ("spine", 12, "gunmetal2", "umbra_violet", "neon_violet"),
    "nightfall": ("box", 8, "umbra_black", "gunmetal2", "neon_violet"),
    "lmg": ("belt", 12, "war_red2", "gunmetal2", "brass"), "knuckle": ("box", 5, "war_red2", "hazard", "copper"),
    "warhound": ("curve", 11, "war_red2", "gunmetal2", "hazard"), "ironclad": ("round", 3, "gunmetal2", "hazard", "war_red"),
    "cerberus": ("pack", 10, "war_red2", "gunmetal2", "ivory2"),
    "machpistol": ("box", 8, "opt_yellow", "opt_iron", "brass"), "launcher": ("ring", 9, "opt_iron", "opt_yellow", "copper"),
    "arcwelder": ("tank", 11, "opt_yellow", "opt_iron", "jet_pale"), "piledriver": ("tank", 8, "opt_iron", "opt_yellow", "lamp_red"),
    "sapper": ("disc", 7, "opt_iron2", "opt_yellow", "neon_red"),
    "volt": ("cell", 5, "helix_white", "helix_white2", "helix_glow"), "echo": ("cell", 8, "helix_white", "neon_cyan2", "helix_glow"),
    "frostline": ("tank", 10, "helix_white", "helix_white2", "neon_cyan"), "prism": ("shard", 9, "helix_glow", "helix_white2", "neon_cyan"),
    "coilstorm": ("drum", 9, "helix_white", "copper", "helix_glow"),
    "dmr": ("box", 6, "corv_navy", "corv_gold", "helix_glow"), "magistrate": ("ring", 6, "corv_navy", "corv_gold", "ivory"),
    "verdict": ("curve", 9, "corv_navy", "corv_gold", "brass"), "gavel": ("round", 4, "corv_navy", "corv_gold", "ivory"),
    "nightjar": ("box", 10, "corv_navy", "gunmetal2", "jet_pale"),
    "energy": ("shard", 9, "neon_violet", "umbra_violet", "umbra_seam"), "caromel": ("box", 7, "copper", "corv_navy", "brass"),
    "arc9": ("cell", 9, "helix_white", "neon_cyan2", "helix_glow"), "scatterhawk": ("box", 9, "war_red", "hazard", "steel"),
    "leech": ("sac", 6, "red_glow_dim", "umbra_violet", "red_glow"), "maul": ("drum", 10, "war_red2", "rust2", "hazard"),
    "reliquary": ("shard", 12, "umbra_seam", "gold", "oru_glow"),
}


def load(name):
    """A gun's magazine, cell, shell or whatever it eats, standing up."""
    kind, n, body, edge, shows = LOADS[name]
    m = fine(26, 26, 2 * n + 6)
    x, y, z = np.broadcast_arrays(*m._grid())
    r = np.hypot(x, y)
    if kind in ("box", "curve"):
        bend = x + (0.035 * (z - n * 1.6) ** 2 - 1.5 if kind == "curve" else 0)
        s = (np.abs(bend) < 2.6) & (np.abs(y) < 1.5)
        m.fill(s & (z < n * 1.6), body)
        m.fill(s & (z < 1.6), edge)
        m.fill(s & (np.abs(z - n * 0.8) < 0.7), edge)
        m.fill((np.abs(bend) < 1.6) & (np.abs(y) < 1) & (z >= n * 1.6) & (z < n * 1.6 + 2), shows)
    elif kind == "drum":
        q = np.hypot(x, z - n * 0.75)
        m.fill((q < n * 0.72) & (np.abs(y) < 3), body)
        m.fill((q < n * 0.72) & (q > n * 0.56) & (np.abs(y) < 3.6), edge)
        m.fill((q < n * 0.26) & (np.abs(y) < 4), shows)
        m.fill((np.abs(x) < 2) & (np.abs(y) < 1.6) & (z > n * 1.3) & (z < n * 1.9), edge)
    elif kind == "ring":
        for i in range(6):
            a = i * np.pi / 3
            q = np.hypot(x - n * 0.5 * np.cos(a), y - n * 0.5 * np.sin(a))
            m.fill((q < n * 0.24) & (z < n), shows)
            m.fill((q < n * 0.24) & (z < 1.4), edge)
        m.fill((r < n * 0.75) & (np.abs(z - 2) < 1), body)
    elif kind == "round":
        for i in range(2 if n < 4 else 1):
            q = np.hypot(x, y - (i * 2 - 1) * (n * 0.62) * (n < 4))
            m.fill((q < n * 0.55) & (z < n * 2.4), body)
            m.fill((q < n * 0.62) & (z < n * 0.7), edge)
            m.fill((q < n * 0.35) & (z >= n * 2.4) & (z < n * 2.4 + 1), shows)
    elif kind == "shell":
        w = 4.4 * np.sqrt(np.clip((n * 1.8 - z) / (n * 0.7), 0, 1))
        m.fill(r < w, body)
        m.fill((r < w) & (z > n * 1.2), shows)
        m.fill((r < w + 0.6) & (np.abs(z - n * 0.5) < 1), edge)
    elif kind == "cell":
        m.fill((np.abs(x) < 2.6) & (np.abs(y) < 2.6) & (z < n * 1.5), body)
        m.fill((r < 3) & (z > 2) & (z < n * 1.5 - 2), shows)
        for h in (0.8, n * 0.75, n * 1.5 - 0.8):
            m.fill((np.maximum(np.abs(x), np.abs(y)) < 3) & (np.abs(z - h) < 1), edge)
    elif kind == "tank":
        m.fill((r < 3.6) & (z < n * 1.5), body)
        m.fill((r < 3.8) & (np.abs(z - n * 0.75) < 1.2), shows)
        m.fill((r < 3.9) & (z < 1.3), edge)
        m.fill((r < 1.6) & (z < n * 1.5 + 3), edge)
    elif kind == "disc":
        a = np.arctan2(y, x)
        m.fill((np.abs(z - 2) < 1.2) & (r < n * (0.78 + 0.2 * ((a / (2 * np.pi) * 10) % 1))), body)
        m.fill((np.abs(z - 2) < 1.6) & (r < n * 0.62), edge)
        m.fill((np.abs(z - 2) < 2.2) & (r < n * 0.26), shows)
    elif kind == "sac":
        q = np.sqrt((x / 0.9) ** 2 + y ** 2 + ((z - n) / 1.2) ** 2)
        b = fbm(points(m) / 2.6 + 9, n + 3, 2)
        m.fill(q < n * 0.8, body)
        m.fill((q < n * 0.86) & (b > 0.56), shows)
        m.fill((q < n * 0.95) & (np.abs(((np.arctan2(y, x) / np.pi * 2.5) % 1) - 0.5) < 0.12), edge)
    elif kind == "spine":
        for i in (-1, 0, 1):
            t = np.clip(1 - z / (n * 1.8), 0, 1)
            m.fill(np.hypot(x - i * 3, y) < 1.6 * t ** 0.6, body if i else edge)
        m.fill((np.abs(x) < 5) & (np.abs(y) < 1.6) & (np.abs(z - 3) < 1.2), shows)
    elif kind == "belt":
        m.fill((np.abs(x) < 6) & (np.abs(y) < 3.6) & (z < 10), body)
        m.fill((np.abs(x) < 6.4) & (np.abs(y) < 4) & (np.abs(z - 9) < 1), edge)
        for i in range(8):
            cx, cz = 5 - i * 1.6, 11 + 5 * np.sin(i / 7 * np.pi)
            m.fill((np.hypot(x - cx, z - cz) < 1.1) & (np.abs(y) < 3), shows)
    elif kind == "pack":
        for sx, sy in ((-2.6, -1.5), (2.6, -1.5), (0, 3.0)):
            q = np.hypot(x - sx, y - sy)
            m.fill((q < 2.5) & (z < 13), shows)
            m.fill((q < 2.5 * np.clip((18 - z) / 5, 0, 1)) & (z >= 13), body)
        m.fill((r < 6) & (np.abs(z - 4) < 1), edge)
    else:                                         # a crystal in its collar
        q = np.abs(x) + np.abs(y)
        m.fill(q < 4.2 * np.clip(np.minimum(z / 3.0 + 0.4, (n * 1.9 - z) / (n * 0.7)), 0, 1), body)
        m.fill(q < 1.8 * np.clip((n * 1.6 - z) / 4.0, 0, 1), shows)
        m.fill((r < 3.4) & (np.abs(z - 3) < 1), edge)
    return m


class Fx:
    """A box of heat. o: where the muzzle, the nose or the strike is."""

    def __init__(self, sx, sy, sz, o, u, seed):
        self.m = fine(sx, sy, sz)
        self.p = points(self.m) - np.array([o - sx / 2.0, 0, sz / 2.0])
        self.heat = np.full(self.p.shape[:3], -9.0)
        self.over = []
        self.u = u
        self.rng = np.random.default_rng(seed)
        self.seed = seed % 40
        self.n = fbm(self.p / 2.8 + 21 + u * 6, self.seed + 5, 2)
        self.x, self.y, self.z = (self.p[..., i] for i in range(3))
        self.r = np.linalg.norm(self.p, axis=-1)

    def hot(self, mask, heat):
        self.heat = np.where(mask, np.maximum(self.heat, np.clip(heat, 0, 2)), self.heat)

    def mat(self, mask, name):
        self.over.append((mask, name))

    def model(self, ramp):
        solid = self.heat > -1
        for i, name in enumerate(RAMPS[ramp]):
            self.m.fill(solid & (self.heat >= STEPS[i]) & (self.heat < STEPS[i + 1]), name)
        for mask, name in self.over:
            self.m.fill(mask, name)
        if not self.m.g.any():
            self.m.g[self.m.sx // 2, self.m.sy // 2, self.m.sz // 2] = V.M[RAMPS[ramp][3]]
        return self.m

    # ---------------------------------------------------- layers of a blast

    def tongue(self, d, length, w, at=(0, 0, 0), late=0.0):
        """One tongue of fire along d: out at once, then torn off the muzzle."""
        d = np.array(d, float) / np.linalg.norm(d)
        u = max(0.0, self.u - late)
        q = self.p - np.array(at, float)
        far = length * (0.62 + 0.38 * min(1.0, u * 4))
        t = (q @ d) / far
        off = np.linalg.norm(q - (q @ d)[..., None] * d, axis=-1)
        rad = w * (1.0 - np.clip(t, 0, 1)) ** 0.7 * np.clip(t * 5 + 0.55, 0, 1) * (0.5 + 1.0 * self.n) * (1 - 0.35 * u)
        tail = 0.85 * max(0.0, u - 0.2) ** 0.8
        s = (t > tail * 0.8) & (t < 1) & (off < rad) & (self.n > 0.62 * max(0.0, u - 0.3))
        self.hot(s, 1.16 - 0.95 * u - 0.45 * np.clip(t, 0, 1) - 0.34 * off / np.maximum(rad, 0.4) + 0.5 * (self.n - 0.5))

    def jets(self, n, fwd, length, w, turn=0.0, jitter=0.25):
        """n tongues round the barrel, leaning forward by fwd."""
        for i in range(n):
            a = 2 * np.pi * (i + turn + jitter * (self.rng.random() - 0.5)) / n
            self.tongue((fwd, np.cos(a), np.sin(a)), length * self.rng.uniform(0.85, 1.1), w)

    def sides(self, x, lean, length, w):
        """A pair of gas jets out of the sides of a muzzle brake."""
        for s in (-1, 1):
            self.tongue((lean, s, 0.12), length, w, at=(x, 0, 0))

    def ball(self, r, at=(0, 0, 0), boil=1.0):
        """A small fireball: rolls outward, hollows, ends as soot."""
        u = self.u
        q = self.p - np.array(at, float)
        k = np.linalg.norm(q, axis=-1)
        d = q / np.maximum(k, 1e-3)[..., None]
        big = r * (0.42 + 0.58 * (1 - (1 - u) ** 2.4))
        fold = 1 - np.abs(2 * fbm(d * 2.6 + 20 + u, self.seed + 3, 2) - 1)
        edge = big * np.clip(0.35 + 0.75 * fold * boil, 0.4, 1.0)
        puff = fbm(q / 4.0 + 30 - d * u * 2, self.seed + 9, 2)
        s = (k < edge) & (puff > 0.2 + 0.5 * max(0.0, u - 0.25))
        self.hot(s, 1.05 - 1.15 * u + 0.9 * (puff - 0.5) + 0.5 * (fold - 0.7) + 0.6 * np.clip((edge - k) / max(big, 1), 0, 1))

    def core(self, r, h=1.3):
        if self.u < 0.6:
            self.hot(self.r < r * (1 - 0.8 * self.u) * (0.7 + 0.6 * self.n), h - self.u)

    def rings(self, xs, r, w=1.1, h=1.0, fly=10.0, grow=1.2):
        """Rings of gas or light round the line of fire, opening as they fly."""
        off = np.hypot(self.y, self.z)
        for i, x0 in enumerate(xs):
            R = r * (0.45 + grow * self.u) * (1 - 0.16 * i)
            s = np.hypot(off - R, self.x - x0 - fly * self.u) < w * (1.1 - 0.5 * self.u)
            self.hot(s & (self.n > 0.75 * max(0.0, self.u - 0.45)), h - 0.75 * self.u - 0.08 * i)

    def flat_ring(self, r, w=1.6, h=0.9):
        """A ring that rolls out along the floor plane."""
        R = r * (0.25 + 0.75 * (1 - (1 - self.u) ** 2))
        s = np.hypot(np.hypot(self.x, self.y) - R, self.z * 1.3) < w * (1.2 - 0.6 * self.u) * (0.6 + 0.8 * self.n)
        self.hot(s & (self.n > 0.6 * max(0.0, self.u - 0.3)), h - 0.8 * self.u + 0.4 * (self.n - 0.5))

    def needles(self, n, far, w=1.0, back=0.0, h=1.1, cone=None):
        """Slivers of burning metal thrown out: all round, or in a cone
        (cos of its half angle) along +x; back > 0 leans them at the shooter."""
        u = self.u
        for d in spread(n * (1 if cone is None else 7), self.seed + 11):
            if cone is not None and d[0] < cone:
                continue
            d = d + np.array([-back, 0, 0])
            d = d / np.linalg.norm(d)
            f = far * self.rng.uniform(0.6, 1.0)
            tip = f * (1 - (1 - min(1.0, u * 1.1 + 0.3)) ** 2.2)
            tail = tip * min(0.92, 0.1 + 0.95 * u)
            t = self.p @ d
            off = np.linalg.norm(self.p - t[..., None] * d, axis=-1)
            s = (t > tail) & (t < tip) & (off < w * (1.25 - 0.6 * u))
            self.hot(s, h - 0.75 * u - 0.35 * (tip - t) / max(tip - tail, 1))

    def forks(self, n, far, w=0.9, ahead=None, h=1.25):
        """Lightning: crooked arms that jump to a new place every frame."""
        k = int(round(self.u * 4))
        rng = np.random.default_rng(self.seed * 31 + k)
        for i in range(n):
            a = 2 * np.pi * (i + rng.random()) / n
            d = np.array([rng.uniform(-0.6, 0.6) if ahead is None else ahead, np.cos(a), np.sin(a)])
            d /= np.linalg.norm(d)
            at = np.zeros(3)
            reach = far * rng.uniform(0.7, 1.0) * (0.7, 1.0, 0.95, 0.8, 0.55)[k]
            steps = 5
            for j in range(steps):
                to = d * reach * (j + 1) / steps + rng.normal(0, reach * 0.1, 3)
                ab = to - at
                ln = max(1e-3, float(ab @ ab))
                t = np.clip(((self.p - at) @ ab) / ln, 0, 1)
                off = np.linalg.norm(self.p - at - t[..., None] * ab, axis=-1)
                self.hot(off < w * (1.25 - 0.13 * j), h - 0.12 * j - 0.5 * self.u)
                at = to

    def drops(self, n, far, size, cone=0.4, fall=6.0, h=0.9, back=0.0):
        """Gobs of something wet, thrown and falling, a string behind each."""
        u = self.u
        for i in range(n):
            a = self.rng.uniform(0, 2 * np.pi)
            lean = self.rng.uniform(0.2, 1.0) * cone
            d = np.array([1.0 - 2.0 * back, lean * np.cos(a) * 1.4, lean * np.sin(a)])
            f = far * self.rng.uniform(0.45, 1.0)
            at = d * f * (0.25 + 0.75 * u) - np.array([0, 0, fall * u * u])
            sz = size * self.rng.uniform(0.55, 1.15) * (1.1 - 0.45 * u)
            self.hot(np.linalg.norm(self.p - at, axis=-1) < sz, h - 0.35 * u + 0.4 * (self.n - 0.5))
            t = np.clip((self.p @ at) / max(1e-3, float(at @ at)), 0.45 + 0.5 * u, 1)
            self.hot(np.linalg.norm(self.p - t[..., None] * at, axis=-1) < sz * 0.38, h - 0.3 - 0.4 * u)

    def bits(self, n, far, size, mats, cone=None, back=0.0, fall=5.0):
        """Solid pieces that fly apart: coins, bone, ice, plate, wood."""
        u = self.u
        for i, d in enumerate(spread(n * (1 if cone is None else 6), self.seed + 17)):
            if cone is not None and d[0] < cone:
                continue
            d = d + np.array([-back, 0, 0])
            f = far * self.rng.uniform(0.55, 1.0)
            at = d / np.linalg.norm(d) * f * (0.2 + 0.8 * (1 - (1 - u) ** 1.8)) - np.array([0, 0, fall * u * u])
            q = self.p - at
            turn = self.rng.uniform(0, 3) + u * 3
            qa = q[..., 0] * np.cos(turn) + q[..., 1] * np.sin(turn)
            qb = -q[..., 0] * np.sin(turn) + q[..., 1] * np.cos(turn)
            sz = size * self.rng.uniform(0.6, 1.15) * (1.0 if u < 0.8 else 0.7)
            self.mat((np.abs(qa) / 1.7 + np.abs(qb) + np.abs(q[..., 2]) < sz), mats[i % len(mats)])

    def spikes(self, n, far, w, mats, cone=0.1, back=1.2):
        """Crystals or bone growing out of the place that was struck."""
        g = (0.45, 0.85, 1.0, 1.0, 0.8)[int(round(self.u * 4))]
        for i, d in enumerate(spread(n, self.seed + 23)):
            d = d + np.array([-back, 0, 0.2])
            d /= np.linalg.norm(d)
            f = far * self.rng.uniform(0.55, 1.0) * g
            t = self.p @ d
            off = np.abs(self.p - t[..., None] * d).sum(axis=-1)
            s = (t > (0.0 if self.u < 0.7 else f * 0.35)) & (off < w * np.clip(1 - t / f, 0, 1) * 1.6)
            self.mat(s, mats[i % len(mats)])

    def implode(self, r, h=1.1):
        """Light pulled in along five curved arms to a point, then let go."""
        k = int(round(self.u * 4))
        out = r * (1.0, 0.74, 0.42, 0.7, 1.0)[k]
        a = np.arctan2(self.y, self.x) + self.r * 1.9 / r + k * 0.7
        arm = np.abs(((a / (2 * np.pi) * 5) % 1) - 0.5) < 0.11
        flat = np.abs(self.z) < 1.6
        inner = r * (0.42, 0.2, 0.0, 0.4, 0.74)[k]
        self.hot(flat & arm & (self.r < out) & (self.r > inner) & (self.n > 0.3), h * 0.85 - 0.45 * self.r / r - 0.08 * k)
        self.hot(self.r < r * (0.1, 0.17, 0.32, 0.2, 0.0)[k] * (0.7 + 0.6 * self.n), h * 1.15 - 0.17 * k)

    def cloud(self, r, x, lift=3.0):
        """The gas that is left once the fire is going: torn wisps, so what
        it hangs in front of still shows."""
        if self.u < 0.4:
            return
        r = r * 0.8
        at = np.array([x * 0.8 + 5 * self.u, 0, lift * self.u])
        k = np.linalg.norm((self.p - at) * np.array([0.7, 1, 1]), axis=-1)
        puff = fbm((self.p - at) / 4.2 + 50, self.seed + 14, 2)
        gone = (self.u - 0.4) / 0.6
        self.hot((k < r * (0.55 + 0.35 * self.u) * (0.5 + 0.8 * puff)) & (puff > 0.44 + 0.17 * gone), 0.1 - 0.07 * gone)

    # ------------------------------------------------------ parts of a round

    def streak(self, n, w, h=1.2, dash=0):
        """The wake: n voxels long, white at the nose, cold at the tail."""
        t = 1 + self.x / n                      # 0 at the tail, 1 at the nose
        off = np.hypot(self.y, self.z)
        s = (t > 0) & (t < 1) & (off < w * (0.35 + 0.65 * t) * np.clip((1 - t) * 9 + 0.35, 0, 1) + 0.35)
        if dash:
            s &= (t > 0.55) | (np.floor(self.x + 400 + self.k * dash / 2) % dash < dash * 0.6)
        self.hot(s, h * (0.22 + 0.86 * t) - 0.3 * off / max(w, 0.7))

    def slug(self, n, w, mats, x=0.0):
        """A solid shot, nose at x: jacket, band and tip."""
        t = (self.x - x + n) / n
        off = np.hypot(self.y, self.z)
        s = (t > 0) & (t < 1) & (off < w * np.sqrt(np.clip((1 - t) * 2.6, 0, 1)))
        self.mat(s, mats[0])
        self.mat(s & (t < 0.32) & (t > 0.18), mats[1])
        self.mat(s & (t > 0.72), mats[2])

    def coil(self, n, r, arms, pitch, w=1.0, h=0.9):
        """Threads wound round the line of flight, turning as it flies."""
        t = 1 + self.x / n
        for i in range(arms):
            a = self.x / pitch * 2 * np.pi + 2 * np.pi * i / arms + self.k * 2 * np.pi / 3 / arms * 1.0
            q = np.hypot(self.y - r * np.cos(a), self.z - r * np.sin(a))
            self.hot((t > 0) & (t < 1) & (q < w), h * (0.4 + 0.6 * t))

    def hoops(self, n, count, r, w=0.9, h=0.8):
        """Rings left standing in the wake, wider the older they are."""
        off = np.hypot(self.y, self.z)
        for i in range(count):
            x0 = -n * (i + 0.6 + self.k / 3.0) / (count + 0.7)
            self.hot(np.hypot(off - r * (0.5 + 0.5 * (i + 1) / count), self.x - x0) < w, h - 0.5 * i / count)

    def orb(self, r, x=None, h=1.2):
        x = -r if x is None else x
        q = np.linalg.norm(self.p - np.array([x, 0, 0]), axis=-1)
        b = fbm(self.p / 2.4 + 40 + self.k * 3, self.seed + 31, 2)
        self.hot((q < r) & (b > 0.4 * q / r), h - 0.7 * q / r)

    def zig(self, n, amp, w, step=6):
        """A crooked bolt."""
        t = 1 + self.x / n
        i = np.floor((self.x + 200) / step).astype(int)
        f = ((self.x + 200) / step) % 1
        lat = np.random.default_rng(self.seed + 71 + self.k).uniform(-1, 1, (400, 2)) * amp
        cy = lat[i % 400, 0] * (1 - f) + lat[(i + 1) % 400, 0] * f
        cz = lat[i % 400, 1] * (1 - f) + lat[(i + 1) % 400, 1] * f
        k = np.clip((1 - t) * 4, 0, 1)
        off = np.hypot(self.y - cy * k, self.z - cz * k)
        self.hot((t > 0) & (t < 1) & (off < w * (0.6 + 0.5 * t)), 1.25 * (0.3 + 0.75 * t) - 0.2 * off / w)

    def blade(self, r, thick=1.0, h=1.1, back=0.55):
        """A crescent, points swept back."""
        q = np.hypot(self.x + r, self.y)
        inner = np.hypot(self.x + r * (1 + back), self.y)
        s = (q < r) & (inner > r * 0.98) & (np.abs(self.z) < thick)
        self.hot(s, h - 0.6 * (r - q) / r - 0.3 * np.abs(self.y) / r)

    def star(self, r, n, x, thick=1.0, mat=None, h=1.1):
        """A flat star turning on its own axis."""
        q = np.hypot(self.x - x, self.y)
        a = np.arctan2(self.y, self.x - x) + self.k * 2 * np.pi / n / 3
        edge = r * (0.36 + 0.64 * np.abs(((a / (2 * np.pi) * n) % 1) * 2 - 1) ** 1.6)
        s = (q < edge) & (np.abs(self.z) < thick)
        if mat:
            self.mat(s, mat)
        else:
            self.hot(s, h - 0.6 * q / r)

    def shot_cloud(self, n, w, count, size=1.0, mat=None):
        """Loose shot: a few grains flying together."""
        rng = np.random.default_rng(self.seed + 3)
        for i in range(count):
            at = np.array([-rng.uniform(1, n), rng.uniform(-w, w), rng.uniform(-w, w)])
            q = self.p - at
            self.hot((np.hypot(q[..., 1], q[..., 2]) < size) & (q[..., 0] < 0) & (q[..., 0] > -6), 0.75 + q[..., 0] * 0.09)
            s = np.linalg.norm(q, axis=-1) < size * 1.15
            if mat:
                self.mat(s, mat)
            else:
                self.hot(s, 1.05)


def T(*a, **k):
    return a, k


# A recipe per gun: ramp; the muzzle's box (length, width, height) and layers;
# the round's box, frames and layers (None: gun_shots.py has its model); the
# hit's box size and layers. "ramp" may be a tuple (muzzle, round, hit).
GUNS = {
    # ---- Kessler: honest powder, orange fire and grey smoke
    "pistol": ("brass", (40, 26, 24), [("tongue", T((1, 0, 0), 25, 3.6)), ("jets", T(4, 0.7, 11, 2.0)), ("core", T(4))],
               (34, 8, 8, 1), [("streak", T(32, 1.5, dash=5))],
               26, [("needles", T(9, 12, back=0.7)), ("core", T(4))]),
    "revolver": ("fire", (54, 44, 36), [("tongue", T((1, 0, 0), 32, 5.6)), ("sides", T(-8, -0.1, 20, 2.6)), ("jets", T(5, 0.9, 15, 2.6)), ("ball", T(8, at=(5, 0, 0))), ("cloud", T(9, 14))],
                 (34, 14, 14, 3), [("streak", T(28, 2.4)), ("hoops", T(30, 2, 5)), ("slug", T(10, 2.6, ("copper", "brass", "bare_metal")))],
                 36, [("ball", T(9)), ("needles", T(12, 17, 1.2, back=0.9)), ("bits", T(7, 14, 1.7, ("copper", "bare_metal")))]),
    "smg": ("steel", (32, 26, 24), [("jets", T(3, 1.5, 17, 2.1, turn=0.25)), ("core", T(3.4))],
            (30, 10, 10, 1), [("streak", T(28, 0.9)), ("bits", T(0, 1, 1, ("steel",)))],
            20, [("needles", T(6, 9, 0.9, back=1.0))]),
    "rifle": ("fire", (58, 46, 26), [("tongue", T((1, 0, 0), 36, 4.2)), ("sides", T(1, -0.35, 20, 2.7)), ("sides", T(7, -0.35, 15, 2.2)), ("core", T(4.4))],
              (44, 8, 8, 1), [("streak", T(42, 1.7))],
              30, [("needles", T(10, 14, back=0.8)), ("ball", T(5)), ("cloud", T(8, 0))]),
    "gravedigger": ("soot", (62, 40, 38), [("tongue", T((1, 0, 0), 30, 6.5)), ("ball", T(12, at=(14, 0, 0))), ("cloud", T(15, 20, 5)), ("needles", T(5, 36, 1.0, cone=0.86))],
                    (40, 14, 14, 3), [("streak", T(36, 2.8, 0.8)), ("shot_cloud", T(28, 4, 6, 0.9)), ("slug", T(12, 3.0, ("gunmetal2", "copper", "dark")))],
                    44, [("ball", T(13)), ("needles", T(9, 20, 1.3, back=0.6)), ("bits", T(12, 19, 2.2, ("rock1", "rock2", "gunmetal2"), back=0.6)), ("cloud", T(16, -2, 6))]),
    # ---- Atlas: drilled, green tracer, everything square and even
    "oathkeeper": ("clean", (40, 30, 26), [("tongue", T((1, 0, 0), 22, 4.0)), ("jets", T(4, 0.55, 14, 2.2, turn=0.5, jitter=0)), ("core", T(4.4))],
                   (30, 10, 10, 1), [("streak", T(28, 1.6)), ("slug", T(9, 2.3, ("olive2", "brass", "bare_metal")))],
                   26, [("needles", T(8, 12, 1.1, back=0.8)), ("flat_ring", T(11, 1.0, 0.8))]),
    "rampart": (("clean", "olive", "olive"), (54, 44, 28), [("tongue", T((1, 0.16, 0), 34, 3.4)), ("tongue", T((1, -0.16, 0), 34, 3.4)), ("sides", T(0, 0.1, 19, 2.4)), ("core", T(4))],
                (42, 12, 12, 1), [("streak", T(40, 1.3)), ("hoops", T(30, 1, 4.5, 0.8, 0.9))],
                32, [("needles", T(8, 13, back=0.8)), ("rings", T((-4,), 11, 1.0, 1.0, fly=-3))]),
    "longbow": ("olive", (84, 40, 40), [("tongue", T((1, 0, 0), 66, 2.6)), ("rings", T((4, 16, 30, 46), 17, 1.2, 1.1, fly=5)), ("forks", T(5, 18, 0.8, ahead=0.4)), ("core", T(5, 1.5))],
                (70, 16, 16, 3), [("streak", T(68, 1.8, 1.4)), ("coil", T(60, 5, 3, 24, 0.9)), ("slug", T(12, 2.4, ("bare_metal", "green_glow", "engine_hot")))],
                44, [("rings", T((-6, 0, 6), 18, 1.1, 1.1, fly=2)), ("needles", T(14, 21, 1.0, h=1.2)), ("core", T(6, 1.5))]),
    "avalanche": ("clean", (56, 52, 36), [("jets", T(8, 1.5, 36, 3.6, jitter=0.1)), ("ball", T(10, at=(8, 0, 0))), ("sides", T(-4, -0.6, 14, 2.4))],
                  (18, 10, 10, 1), [("shot_cloud", T(10, 3, 4, 1.0)), ("streak", T(14, 0.9, 0.8))],
                  22, [("needles", T(6, 10, back=0.9)), ("cloud", T(7, 0))]),
    "goliath": ("fire", (104, 76, 38), [("ball", T(19, at=(22, 0, 0))), ("tongue", T((1, 0, 0), 84, 10)), ("sides", T(-2, -0.3, 34, 5)), ("rings", T((26, 48), 18, 1.6, 0.8, fly=12)), ("cloud", T(22, 40, 6))],
                None, None,
                72, [("ball", T(24)), ("needles", T(20, 35, 1.5)), ("flat_ring", T(35, 2.4)), ("cloud", T(26, 0, 8))]),
    # ---- Rustbanner: dirty, too much powder, scrap in everything
    "shotgun": ("soot", (60, 58, 38), [("jets", T(9, 1.2, 38, 4.0)), ("ball", T(12, at=(9, 0, 0))), ("needles", T(9, 48, 0.9, cone=0.72)), ("cloud", T(15, 22, 5))],
                (16, 10, 10, 1), [("streak", T(14, 1.0, 1.0)), ("slug", T(4, 1.8, ("bare_metal", "steel", "steel")))],
                24, [("needles", T(7, 11, back=0.8)), ("bits", T(4, 10, 1.4, ("steel", "rust2")))]),
    "stubhorn": ("fire", (62, 60, 36), [("tongue", T((1, 0.42, 0), 42, 6)), ("tongue", T((1, -0.42, 0), 42, 6)), ("ball", T(10, at=(5, 5, 0))), ("ball", T(10, at=(5, -5, 0))), ("sides", T(-3, -0.9, 13, 2.4)), ("cloud", T(16, 20, 4))],
                 (16, 12, 12, 1), [("shot_cloud", T(12, 3.5, 3, 1.4, "rust2")), ("streak", T(12, 0.8, 0.7))],
                 26, [("needles", T(6, 12, back=0.8)), ("bits", T(5, 11, 1.8, ("rust2", "copper")))]),
    "rivetdog": ("steel", (32, 34, 26), [("sides", T(-3, 0.0, 15, 2.6)), ("tongue", T((1, 0, 0), 14, 2.8)), ("needles", T(5, 20, 0.9, cone=0.8)), ("cloud", T(8, 3))],
                 None, None,
                 26, [("needles", T(10, 12, 0.9, back=0.9)), ("rings", T((-2,), 7, 1.0, 0.9, fly=-2)), ("bits", T(3, 9, 1.5, ("bare_metal", "steel")))]),
    "cinderjaw": ("fire", (40, 30, 30), [("tongue", T((1, 0, 0), 28, 6)), ("jets", T(5, 2.2, 22, 3.0))],
                  None, None,
                  26, [("ball", T(10)), ("jets", T(4, 0.1, 12, 2.6))]),
    "flywheel": ("steel", (40, 46, 22), [("needles", T(9, 27, 1.0, cone=0.45)), ("flat_ring", T(17, 1.1, 1.0)), ("cloud", T(8, 0))],
                 None, None,
                 38, [("needles", T(16, 18, 1.0, h=1.25)), ("flat_ring", T(17, 1.3, 1.1)), ("bits", T(5, 15, 1.7, ("bare_metal", "war_red2")))]),
    # ---- Vharr: nothing burns, everything is wet
    "spitter": ("acid", (42, 28, 28), [("drops", T(9, 27, 3.0, 0.45)), ("jets", T(4, 0.8, 9, 2.6))],
                None, None,
                40, [("drops", T(12, 17, 3.2, 1.6, 7.0, back=0.75)), ("flat_ring", T(18, 2.2, 0.7)), ("ball", T(9))]),
    "gazer": ("acid", (28, 26, 24), [("rings", T((1, 6), 9, 1.1, 0.9, fly=5)), ("drops", T(4, 15, 1.5, 0.5))],
              None, None,
              22, [("drops", T(6, 9, 1.8, 1.4, back=0.8)), ("needles", T(4, 9, 0.8, back=0.8))]),
    "ribcage": ("blood", (48, 48, 34), [("jets", T(6, 1.0, 28, 2.6, jitter=0.0)), ("bits", T(5, 30, 1.8, ("ivory", "ivory2"), cone=0.55)), ("drops", T(8, 26, 2.2, 0.7))],
                None, None,
                32, [("spikes", T(11, 14, 1.8, ("ivory", "ivory2"))), ("drops", T(7, 12, 2.0, 1.4, back=0.8))]),
    "brood": ("acid", (44, 40, 34), [("drops", T(12, 25, 3.6, 0.8)), ("rings", T((3,), 14, 2.0, 0.6, fly=4)), ("cloud", T(12, 9, 4))],
              None, None,
              56, [("ball", T(17)), ("drops", T(16, 24, 4.0, 1.8, 9.0, back=0.5)), ("bits", T(9, 22, 2.2, ("umbra_black", "ivory2"))), ("flat_ring", T(26, 2.6, 0.7))]),
    "maw": ("blood", (42, 38, 34), [("jets", T(5, 0.9, 20, 4.2)), ("drops", T(7, 26, 2.8, 0.5)), ("core", T(5, 1.2))],
            None, None,
            30, [("drops", T(9, 13, 2.8, 1.5, 6.0, back=0.8)), ("ball", T(8)), ("spikes", T(4, 10, 1.4, ("ivory",)))]),
    # ---- Gilded Barrel: showpieces, gold leaf in the fire
    "highroller": ("royal", (56, 46, 38), [("tongue", T((1, 0, 0), 32, 5.2)), ("jets", T(6, 0.5, 20, 2.6, jitter=0.0)), ("bits", T(5, 26, 2.0, ("gold", "gold2"), cone=0.4)), ("core", T(6, 1.5))],
                   (34, 14, 14, 3), [("streak", T(30, 1.8)), ("star", T(6, 4, -8, 1.0, "gold")), ("slug", T(8, 2.2, ("gold", "gold2", "ivory")))],
                   40, [("needles", T(10, 18, 1.1, back=0.6)), ("bits", T(12, 17, 2.4, ("gold", "gold2"), back=0.6)), ("core", T(6, 1.4))]),
    "sixkings": ("royal", (50, 50, 38), [("jets", T(6, 1.9, 34, 3.4, jitter=0.0)), ("rings", T((2,), 15, 1.4, 1.0, fly=8)), ("core", T(5))],
                 (24, 12, 12, 1), [("streak", T(20, 1.3)), ("slug", T(8, 2.7, ("gold2", "ivory", "gold")))],
                 28, [("needles", T(6, 12, back=0.8)), ("bits", T(6, 12, 1.8, ("gold", "ivory"), back=0.6))]),
    "jadefang": ("jade", (50, 36, 26), [("tongue", T((1, 0.3, 0), 30, 2.8)), ("tongue", T((1, -0.3, 0), 30, 2.8)), ("tongue", T((1, 0, 0), 20, 3.2)), ("core", T(3.8))],
                 (36, 14, 10, 1), [("blade", T(6, 1.2)), ("streak", T(34, 1.0, 1.0))],
                 30, [("needles", T(8, 14, 1.0, back=0.7)), ("bits", T(7, 13, 1.8, ("teal_glow_dim", "teal_glow"), back=0.6))]),
    "longodds": ("royal", (80, 30, 30), [("tongue", T((1, 0, 0), 64, 3.6)), ("rings", T((8, 26), 11, 1.1, 0.9, fly=8)), ("jets", T(4, 0.3, 13, 2.0, turn=0.5, jitter=0.0)), ("cloud", T(9, 26))],
                 (62, 12, 12, 1), [("streak", T(60, 1.5, 1.3)), ("hoops", T(56, 3, 5, 0.8, 0.8)), ("slug", T(12, 2.0, ("gold2", "ivory", "bare_metal")))],
                 40, [("needles", T(13, 19, 1.0, back=0.4, h=1.2)), ("rings", T((-3,), 15, 1.2, 1.0, fly=-4)), ("bits", T(5, 15, 1.8, ("gold",)))]),
    "dragonmouth": (("fire", "fire", "fire"), (92, 74, 38), [("tongue", T((1, 0.0, 0), 80, 9)), ("tongue", T((1, 0.38, 0.05), 66, 5.5)), ("tongue", T((1, -0.38, 0.05), 66, 5.5)), ("ball", T(15, at=(12, 0, 0))), ("sides", T(-3, -0.9, 24, 3.2)), ("needles", T(8, 78, 1.1, cone=0.8)), ("cloud", T(20, 40, 6))],
                    None, None,
                    40, [("ball", T(14)), ("jets", T(6, -0.2, 18, 3.4)), ("needles", T(6, 18, 1.0))]),
    # ---- Umbra: it takes light instead of giving it
    "whisper": ("night", (28, 20, 20), [("cloud", T(7, 6)), ("tongue", T((1, 0, 0), 11, 2.0))],
                (26, 8, 8, 1), [("streak", T(24, 0.8, 0.9, dash=4))],
                22, [("implode", T(8, 0.8))]),
    "shroud": ("night", (26, 24, 20), [("jets", T(2, 0.8, 12, 2.2, jitter=0.0)), ("cloud", T(7, 7))],
               (24, 10, 8, 1), [("blade", T(4, 0.9, 0.9)), ("streak", T(22, 0.7, 0.7))],
               20, [("implode", T(7, 0.75)), ("needles", T(4, 9, 0.8, h=0.7))]),
    "hex": ("violet", (46, 40, 38), [("rings", T((2, 8, 14), 16, 1.3, 1.05, fly=6)), ("forks", T(6, 17, 0.9, ahead=0.8)), ("core", T(5.5, 1.5))],
            (40, 16, 16, 3), [("coil", T(36, 4.6, 2, 18, 1.2, 1.0)), ("orb", T(4.4)), ("streak", T(30, 0.9, 0.9))],
            42, [("implode", T(18, 1.2)), ("forks", T(6, 19, 0.9))]),
    "harrow": ("night", (24, 26, 18), [("cloud", T(6, 2)), ("sides", T(-4, -0.3, 11, 1.4))],
               None, None,
               30, [("implode", T(11, 0.9)), ("bits", T(5, 12, 1.7, ("umbra_violet", "gunmetal2"), back=0.6))]),
    "nightfall": ("violet", (62, 34, 34), [("implode", T(12, 1.1)), ("tongue", T((1, 0, 0), 46, 3.0)), ("rings", T((18, 34), 10, 1.2, 0.8, fly=6))],
                  (52, 16, 16, 3), [("streak", T(50, 2.3, 0.85)), ("coil", T(44, 4.6, 1, 14, 1.2, 0.75)), ("slug", T(13, 2.7, ("umbra_black", "neon_violet", "umbra_black")))],
                  40, [("implode", T(17, 1.0)), ("needles", T(8, 19, 1.0, h=0.9)), ("bits", T(5, 16, 2.0, ("umbra_black", "umbra_violet")))]),
    # ---- WarTech: loud, square and red hot
    "lmg": ("fire", (56, 46, 30), [("jets", T(4, 1.1, 24, 3.2, turn=0.5, jitter=0.0)), ("tongue", T((1, 0, 0), 38, 5)), ("core", T(4.6))],
            (42, 10, 10, 1), [("streak", T(40, 2.1, 1.05, dash=8))],
            28, [("needles", T(8, 13, 1.1, back=0.8)), ("cloud", T(9, 0))]),
    "knuckle": ("fire", (46, 54, 38), [("ball", T(13, at=(9, 0, 0))), ("rings", T((8,), 23, 2.0, 0.95, fly=5)), ("tongue", T((1, 0, 0), 26, 5)), ("cloud", T(12, 12))],
                (24, 16, 16, 1), [("slug", T(10, 4.0, ("war_red2", "hazard", "gunmetal2"))), ("streak", T(22, 2.6, 0.9))],
                44, [("rings", T((-2,), 21, 2.0, 1.1, fly=-4)), ("ball", T(11)), ("needles", T(8, 20, 1.2, back=0.6))]),
    "warhound": ("brass", (62, 50, 30), [("tongue", T((1, 0, 0), 42, 4.6)), ("sides", T(2, 0.35, 24, 3.2)), ("sides", T(-4, -0.2, 17, 2.6)), ("ball", T(8, at=(8, 0, 0))), ("cloud", T(9, 22))],
                 (44, 12, 12, 1), [("streak", T(40, 2.0)), ("slug", T(11, 2.5, ("war_red2", "bare_metal", "gunmetal2")))],
                 34, [("ball", T(9)), ("needles", T(11, 16, 1.1, back=0.8)), ("cloud", T(10, 0))]),
    "ironclad": ("fire", (58, 62, 36), [("jets", T(6, 1.7, 40, 4.6, jitter=0.0)), ("sides", T(-5, 0.0, 28, 3.6)), ("ball", T(11, at=(8, 0, 0))), ("cloud", T(16, 22, 5))],
                 (18, 12, 12, 1), [("slug", T(6, 2.4, ("gunmetal2", "hazard", "bare_metal"))), ("streak", T(16, 1.5, 0.95))],
                 26, [("needles", T(7, 12, 1.1, back=0.8)), ("ball", T(6))]),
    "cerberus": ("fire", (66, 56, 38), [("tongue", T((1, 0.5, 0), 38, 5)), ("tongue", T((1, -0.5, 0), 38, 5)), ("tongue", T((1, 0, 0.1), 44, 5)), ("tongue", T((-1, 0, 0), 9, 5)), ("cloud", T(22, 16, 5))],
                 None, None,
                 64, [("ball", T(21)), ("needles", T(16, 31, 1.3)), ("flat_ring", T(30, 2.0)), ("cloud", T(20, 0, 8))]),
    # ---- Optimus: tools, compressed air, yellow sparks
    "machpistol": ("clean", (36, 28, 24), [("jets", T(3, 0.9, 16, 2.0, jitter=0.0)), ("tongue", T((1, 0, 0), 16, 2.4)), ("core", T(3.2))],
                   (26, 10, 10, 1), [("streak", T(22, 1.0)), ("star", T(3.6, 3, -4, 0.9, "opt_yellow"))],
                   20, [("needles", T(6, 9, 0.9, back=0.8))]),
    "launcher": (("gas", "gas", "fire"), (50, 46, 38), [("rings", T((4,), 17, 2.8, 0.75, fly=14)), ("cloud", T(16, 12, 4)), ("jets", T(5, 1.0, 17, 3.4))],
                 None, None,
                 64, [("ball", T(21)), ("needles", T(16, 31, 1.2)), ("bits", T(8, 28, 2.4, ("opt_iron", "opt_yellow"))), ("cloud", T(18, 0, 7))]),
    "arcwelder": ("torch", (30, 28, 26), [("forks", T(4, 11, 0.8, ahead=0.9)), ("core", T(5, 1.4)), ("needles", T(6, 15, 0.8, cone=0.5))],
                  None, None,
                  34, [("needles", T(14, 16, 0.9, back=1.2, h=1.35)), ("core", T(5, 1.5))]),
    "piledriver": (("gas", "gas", "steel"), (44, 60, 34), [("sides", T(-4, 0.0, 28, 4.2)), ("rings", T((4,), 13, 2.2, 0.8, fly=12)), ("needles", T(6, 30, 1.0, h=1.4, cone=0.75)), ("cloud", T(12, 8))],
                   None, None,
                   50, [("rings", T((-3, 3), 23, 2.2, 0.9, fly=3)), ("bits", T(12, 22, 2.4, ("steel", "opt_iron", "opt_yellow"), back=0.7)), ("needles", T(10, 22, 1.1, h=1.4)), ("cloud", T(14, 0, 5))]),
    "sapper": (("gas", "gas", "brass"), (36, 34, 28), [("rings", T((2,), 12, 1.8, 0.7, fly=10)), ("cloud", T(10, 7))],
               None, None,
               68, [("ball", T(22)), ("flat_ring", T(33, 2.6)), ("needles", T(18, 33, 1.2)), ("bits", T(6, 30, 2.2, ("war_red", "opt_yellow")))]),
    # ---- Helix: clean light, straight lines, no smoke
    "volt": ("arc", (34, 32, 28), [("forks", T(5, 14, 0.9, ahead=0.5)), ("core", T(4, 1.4))],
             (30, 12, 12, 3), [("zig", T(28, 3.4, 1.2, 6)), ("orb", T(3))],
             28, [("forks", T(6, 13, 0.9)), ("core", T(4, 1.4))]),
    "echo": ("arc", (40, 40, 38), [("rings", T((1, 7, 13), 18, 1.1, 1.1, fly=5)), ("core", T(4.5, 1.4))],
             (30, 18, 18, 3), [("hoops", T(26, 3, 7, 1.0, 1.0)), ("orb", T(3.6)), ("streak", T(20, 0.8, 0.9))],
             38, [("rings", T((-5, 0, 5), 17, 1.2, 1.1, fly=0)), ("core", T(5, 1.4))]),
    "frostline": ("frost", (32, 30, 28), [("jets", T(5, 1.6, 18, 2.8)), ("cloud", T(9, 9)), ("bits", T(3, 18, 1.3, ("rock_ice", "helix_white2"), cone=0.6))],
                  None, None,
                  32, [("spikes", T(9, 13, 2.0, ("rock_ice", "liq_ice", "helix_white2"))), ("cloud", T(11, 0, 2))]),
    "prism": ("prism", (64, 46, 38), [("tongue", T((1, 0, 0), 48, 2.6)), ("tongue", T((1, 0.36, 0.0), 34, 2.0)), ("tongue", T((1, -0.36, 0.0), 34, 2.0)), ("rings", T((3,), 15, 1.2, 1.1, fly=2)), ("core", T(5, 1.5))],
              (52, 14, 14, 3), [("coil", T(48, 4.4, 3, 30, 1.0, 1.0)), ("streak", T(50, 1.2, 1.4))],
              42, [("needles", T(6, 20, 1.5, h=1.3)), ("bits", T(9, 18, 2.2, ("neon_cyan", "neon_pink", "oru_glow"))), ("core", T(6, 1.5))]),
    "coilstorm": ("arc", (50, 48, 38), [("forks", T(8, 22, 1.0, ahead=0.7)), ("rings", T((2, 9), 14, 1.2, 0.9, fly=2)), ("core", T(6, 1.5))],
                  None, None,
                  40, [("forks", T(9, 19, 1.0)), ("core", T(5, 1.5)), ("needles", T(5, 18, 0.9))]),
    # ---- Corvane: one clean line, pearl and pale gold
    "dmr": ("torch", (74, 36, 30), [("tongue", T((1, 0, 0), 58, 3.2)), ("sides", T(0, -0.5, 17, 2.2)), ("rings", T((10,), 13, 1.1, 0.9, fly=10)), ("core", T(5, 1.4))],
            (66, 8, 8, 1), [("streak", T(64, 1.6, 1.4))],
            40, [("needles", T(14, 19, 1.0, back=0.5, h=1.25)), ("rings", T((-2,), 13, 1.1, 1.0, fly=-3)), ("core", T(5, 1.4))]),
    "magistrate": ("pearl", (58, 40, 34), [("tongue", T((1, 0, 0), 42, 3.2)), ("jets", T(4, 0.0, 17, 2.0, jitter=0.0)), ("core", T(5, 1.4)), ("cloud", T(8, 16))],
                   (44, 12, 12, 1), [("streak", T(42, 1.3, 1.3)), ("slug", T(10, 2.3, ("ivory", "gold2", "bare_metal"))), ("star", T(5, 4, -11, 0.9))],
                   34, [("star4", T(16)), ("needles", T(8, 16, 1.0, back=0.7))]),
    "verdict": ("pearl", (56, 34, 26), [("tongue", T((1, 0, 0), 40, 2.8)), ("jets", T(3, 0.6, 17, 2.4, turn=0.25, jitter=0.0)), ("core", T(3.8, 1.4))],
                (46, 8, 8, 1), [("streak", T(44, 1.1, 1.35, dash=10))],
                28, [("star3", T(13)), ("needles", T(5, 12, 0.9, back=0.8))]),
    "gavel": (("pearl", "pearl", "steel"), (60, 60, 38), [("rings", T((6, 18), 24, 2.0, 1.0, fly=9)), ("tongue", T((1, 0, 0), 44, 6.5)), ("sides", T(-2, -0.5, 22, 3)), ("cloud", T(13, 20))],
              (28, 18, 18, 1), [("slug", T(15, 4.6, ("gunmetal2", "gold2", "ivory"))), ("streak", T(26, 2.8, 0.95))],
              52, [("rings", T((-3,), 25, 2.4, 1.1, fly=-3)), ("flat_ring", T(24, 2.0)), ("bits", T(9, 22, 2.4, ("gunmetal2", "ivory"), back=0.6)), ("needles", T(10, 23, 1.2))]),
    "nightjar": ("gas", (28, 22, 22), [("cloud", T(7, 6)), ("tongue", T((1, 0, 0), 13, 1.8))],
                 (30, 12, 8, 1), [("streak", T(28, 0.8, 1.2)), ("blade", T(4.6, 0.8, 1.2, 0.35))],
                 22, [("needles", T(5, 10, 0.8, back=0.9, h=0.9)), ("cloud", T(6, 0))]),
    # ---- never sold
    "energy": ("violet", (54, 48, 38), [("implode", T(16, 1.3)), ("rings", T((8, 20), 17, 1.6, 0.9, fly=8)), ("tongue", T((1, 0, 0), 32, 4))],
               (40, 26, 26, 3), [("orb", T(9)), ("coil", T(36, 9.5, 3, 40, 1.2, 0.8)), ("streak", T(38, 3.0, 0.8))],
               60, [("implode", T(27, 1.3)), ("flat_ring", T(28, 1.8, 1.0)), ("forks", T(6, 26, 1.0))]),
    "caromel": ("brass", (44, 34, 28), [("jets", T(5, 0.9, 20, 2.6)), ("tongue", T((1, 0, 0), 25, 3.6)), ("bits", T(3, 20, 1.6, ("copper",), cone=0.5))],
                (32, 12, 12, 3), [("star", T(5, 5, -5, 1.0, "copper")), ("streak", T(30, 1.1, 1.0))],
                28, [("needles", T(8, 13, 1.0, h=1.2)), ("rings", T((0,), 11, 1.0, 1.0, fly=0))]),
    "arc9": ("arc", (66, 44, 38), [("forks", T(7, 21, 1.1, ahead=1.2)), ("tongue", T((1, 0, 0), 48, 3.6)), ("rings", T((5, 16, 28), 14, 1.3, 1.0, fly=5)), ("core", T(6, 1.5))],
             (52, 16, 16, 3), [("zig", T(50, 5, 1.7, 7)), ("streak", T(44, 1.2, 1.2)), ("orb", T(4.6))],
             44, [("forks", T(9, 21, 1.2)), ("ball", T(9)), ("core", T(6, 1.5))]),
    "scatterhawk": ("fire", (58, 58, 34), [("jets", T(7, 1.5, 38, 2.8)), ("bits", T(6, 40, 1.8, ("steel", "war_red2"), cone=0.6)), ("ball", T(10, at=(7, 0, 0))), ("cloud", T(12, 18))],
                    (26, 14, 14, 1), [("slug", T(14, 3.6, ("war_red2", "hazard", "steel"))), ("streak", T(24, 1.8, 0.9))],
                    26, [("bits", T(7, 12, 1.6, ("steel", "bare_metal"), back=0.6)), ("needles", T(6, 12, back=0.8))]),
    "leech": ("blood", (34, 28, 26), [("forks", T(4, 13, 0.9, ahead=1.2, h=1.0)), ("core", T(4, 1.1)), ("drops", T(3, 15, 1.6, 0.4, 3.0))],
              (28, 10, 10, 3), [("coil", T(26, 2.8, 2, 12, 1.0, 0.95)), ("streak", T(20, 0.8, 0.8))],
              24, [("drops", T(7, 11, 1.9, 1.3, 0.0, back=0.9)), ("core", T(4, 1.1))]),
    "maul": ("fire", (76, 76, 38), [("jets", T(10, 1.4, 52, 5.0)), ("ball", T(17, at=(13, 0, 0))), ("sides", T(-4, -0.7, 26, 4)), ("needles", T(10, 64, 1.1, cone=0.7)), ("cloud", T(20, 28, 6))],
             (18, 14, 14, 1), [("slug", T(8, 3.0, ("dark", "war_red", "gunmetal2"))), ("streak", T(16, 1.6, 1.0))],
             32, [("ball", T(8)), ("needles", T(8, 15, 1.2, back=0.7)), ("bits", T(5, 14, 2.0, ("rust2", "steel")))]),
    "reliquary": ("violet", (88, 46, 38), [("tongue", T((1, 0, 0), 70, 3.4)), ("implode", T(14, 1.2)), ("rings", T((12, 28, 46, 62), 15, 1.2, 1.0, fly=4)), ("forks", T(5, 19, 0.9, ahead=0.3))],
                  (72, 20, 20, 3), [("streak", T(70, 1.9, 1.4)), ("coil", T(64, 6.5, 2, 32, 1.1, 1.0)), ("hoops", T(60, 3, 7, 0.9, 0.8))],
                  52, [("implode", T(23, 1.3)), ("needles", T(12, 25, 1.1, h=1.2)), ("forks", T(5, 22, 0.9))]),
}


def cross(f, r, n):
    """A flat star of light where it struck: n points, square to the shot."""
    a = np.arctan2(f.z, f.y) + (np.pi / 2 if n == 3 else 0)
    q = np.hypot(f.y, f.z)
    grow = r * (0.6 + 0.4 * min(1.0, f.u * 3)) * (1 - 0.3 * f.u)
    edge = grow * np.abs(((a / (2 * np.pi) * n) % 1) * 2 - 1) ** 3.2 + 1.0
    f.hot((q < edge) & (np.abs(f.x) < 1.6) & (q > f.u * r * 0.5), 1.3 - 0.8 * f.u - 0.4 * q / r)


def build(spec, layers, ramp, u, o, seed, k=0):
    f = Fx(spec[0], spec[1], spec[2], o, u, seed)
    f.k = k
    for name, (a, kw) in layers:
        if name in ("star3", "star4"):
            cross(f, a[0], int(name[-1]))
        else:
            getattr(f, name)(*a, **kw)
    return f.model(ramp)


# The named outlaws' own guns (gun_houses.py NAMED): the house gun's effects in
# their own fire: (the gun, ramp, magazine colours).
NAMED = {
    "lastrites": ("gravedigger", "torch", ("umbra_black", "brass", "jet_pale")),
    "turncoat": ("flywheel", "brass", ("atlas_cream", "steel", "corv_navy")),
    "hushmoney": ("whisper", "royal", ("gunmetal", "gold", "oru_glow")),
    "clearday": ("longbow", "arc", ("helix_white", "bare_metal", "neon_cyan")),
    "firefly": ("gazer", "royal", ("atlas_green", "gold", "fire_yellow")),
    "bitterroot": ("spitter", "fire", ("wood_warm2", "ivory2", "fire_yellow")),
    "lullaby": ("maw", "violet", ("ivory2", "umbra_violet", "umbra_seam")),
}
for _k, (_b, _ramp, _cols) in NAMED.items():
    GUNS[_k] = (_ramp,) + GUNS[_b][1:]
    LOADS[_k] = LOADS[_b][:2] + _cols
    if _b in BLASTS:
        BLASTS[_k] = BLASTS[_b]


# What grows its own shots (vharr_foot.py gunner): no gun, no magazine, so
# where it comes out is measured here, off the pose it fires in.
GROWN = {"vh_spine": [40.0, -5.7, 36.5]}
GUNS["vh_spine"] = ("blood", (46, 36, 30), [("tongue", T((1, 0, 0), 24, 3.6)), ("needles", T(6, 26, 1.1, cone=0.8)), ("bits", T(5, 18, 1.8, ("ivory2", "red_dark"))), ("core", T(4))],
                    (28, 10, 10, 1), [("slug", T(16, 1.8, ("ivory2", "ivory", "red2"))), ("streak", T(24, 1.1))],
                    30, [("needles", T(9, 14, 1.1, back=0.8)), ("bits", T(6, 14, 2.0, ("ivory2", "red_dark"))), ("ball", T(6))])


def gun(name):
    """All models of one gun: {model name: Model}."""
    ramp, mbox, mz, rbox, rd, hbox, ht = GUNS[name]
    ramps = ramp if isinstance(ramp, tuple) else (ramp,) * 3
    seed = sum(ord(c) * (i + 3) for i, c in enumerate(name))
    out = {}
    if name not in GROWN:
        out["vx_gfx_%s_mag" % name] = load(name)
    for k in range(FRAMES):
        out["vx_gfx_%s_m%d" % (name, k)] = build(mbox, mz, ramps[0], k / (FRAMES - 1.0), BACK, seed, k)
    n = BLASTS.get(name, FRAMES)
    for k in range(n):
        u = k / (n - 1.0)
        out["vx_gfx_%s_h%d" % (name, k)] = build((hbox, hbox, min(hbox, 44)), ht, ramps[2], u, hbox / 2.0, seed + 7, k)
    if rbox:
        for k in range(rbox[3]):
            out["vx_gfx_%s_r%d" % (name, k)] = build(rbox, rd, ramps[1], 0.0, rbox[0] - 1, seed + 13, k)
    return out


def export(name):
    for n, m in gun(name).items():
        m.export(n, blend=False, preview=False)
    return name


def tips():
    """Where the muzzle is from the middle of whoever holds it, in fine
    voxels: forward, left, up (guns.py held())."""
    import json
    import guns
    out = dict(GROWN)
    for key in GUNS:
        if key in GROWN:
            continue
        s = guns.GUNS[key]()
        at = guns.HOLDS[guns.hold_pose(key, False)][0]
        far = int(np.nonzero(s.g[:, :, s.barrel_z].any(axis=1))[0].max()) + 1
        out[key] = [round(at[0] - s.grip[0] - 0.5 + far, 1), at[1], round(at[2] - s.grip[1] + s.barrel_z, 1)]
    with open(os.path.join(V.OUT, "gun_fx.json"), "w") as f:
        json.dump(out, f, indent=1, sort_keys=True)


def main():
    tips()
    from multiprocessing import Pool
    names = sys.argv[1:] or list(GUNS)
    with Pool() as pool:
        for n in pool.imap_unordered(export, names):
            print("built", n)


if __name__ == "__main__":
    main()
