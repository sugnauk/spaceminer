"""War battlefield giants (voxel): warships several times the size of a
fleet's flagship, cut into pieces side by side so each texture stays small
enough for the web build. Run from the repo root:

    python3 art/voxel/pipeline/titans.py [name ...]

vx_titan_<fleet>_0..4   a fleet's titan (concord, vharr, rust), bow at +x
vx_titan_<fleet>_brk_N  the same piece torn off the ship, its decks open
vx_titan_<fleet>.json   where everything on it is, in world units from its
                        centre (y down): guns, bays, core, trench, arches, deck
vx_tpart_<fleet>_gun    a heavy battery (turns), _gun_x burnt out
vx_tpart_<fleet>_bay    a launch hangar, _bay_x burnt out
vx_tpart_<fleet>_core   the reactor's armoured lid, shut; _core_x blown off
vx_tpart_<fleet>_arch   a gate arch over the trench, _gate its bars of light
vx_tpart_shell_<fleet>  a heavy round; vx_tpart_bomb your bomb
vx_warhulk_N, vx_warhulk_b_N   dead titans' broken hulls

Every piece's manifest carries "fine" (drawn bigger than the ships' voxel);
piece i's centre is (i - (pieces - 1) / 2) * PIECE along x. Drawn by
godot/src/galaxy/titans.gd.
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402
from PIL import Image  # noqa: E402

import voxlib as V  # noqa: E402

PIECE = 120


def blotch(rng, shape, n):
    """0..1 noise in blocks n across, for burns that read as patches."""
    big = rng.random(tuple(k // n + 1 for k in shape))
    for ax in range(len(shape)):
        big = np.repeat(big, n, axis=ax)
    return big[tuple(slice(0, k) for k in shape)]


FINE = 1.6
WU = V.VOXEL * FINE                          # world units per titan voxel


class Big:
    """A voxel grid built from 2D masks, quick enough for a 600 long hull."""
    fine = FINE                              # a bigger model overrides both
    wu = WU

    def __init__(self, sx, sy, sz, seed):
        self.m = V.Model(sx, sy, sz)
        self.g = self.m.g
        self.x, self.y = np.broadcast_arrays(*self.m.xy())
        self.rng = np.random.default_rng(seed)
        self.map = {"guns": [], "bays": [], "arches": []}

    def seat(self, kind, cx, cy, r):
        """A flat armoured seat for a part drawn on its own; z of its top."""
        z = int(self.h()[self.disc(cx, cy, r)].max())
        self.slab(self.disc(cx, cy, r + 2), max(0, z - 12), z, "gunmetal2")
        self.slab(self.disc(cx, cy, r), max(0, z - 12), z + 1, "gunmetal")
        self.map[kind].append([round(cx * self.wu, 1), round(-cy * self.wu, 1), round((z + 1) * self.wu, 1)])

    def h(self):
        return self.m.heights()

    def slab(self, mask, z0, z1, mat, top=None, rim=None):
        z0, z1 = int(z0), int(min(z1, self.g.shape[2]))
        self.g[mask, z0:z1] = V.M[mat]
        if top:
            self.g[mask, z1 - 1] = V.M[top]
        if rim:
            e = mask & ~self.inset(mask, 1)
            self.g[e, z1 - 1] = 0
            if z1 - 2 >= z0:
                self.g[e, z1 - 2] = V.M[rim]
        return mask

    @staticmethod
    def inset(mask, n):
        for _ in range(n):
            p = np.pad(mask, 1)
            mask = p[1:-1, 1:-1] & p[2:, 1:-1] & p[:-2, 1:-1] & p[1:-1, 2:] & p[1:-1, :-2]
        return mask

    def top(self, mask, mat):
        h = self.h()
        i, j = np.nonzero(mask & (h > 0))
        self.g[i, j, h[i, j] - 1] = V.M[mat]

    def rect(self, x0, x1, y0, y1):
        return (self.x > x0) & (self.x < x1) & (self.y > y0) & (self.y < y1)

    def disc(self, cx, cy, r):
        return np.hypot(self.x - cx, self.y - cy) < r

    def plates(self, mask, alt, seam, w=19, d=13):
        """Staggered armour plates: some a shade darker, thin seams between."""
        row = np.floor((self.y + 500) / d).astype(int)
        px = self.x + 700 + (row % 3) * w / 3.0
        col = np.floor(px / w).astype(int)
        tone = (col * 7919 + row * 104729) % 11
        self.top(mask & (tone < 4), alt)
        self.top(mask & ((np.mod(px, w) < 1) | (np.mod(self.y + 500, d) < 1)), seam)

    def greeble(self, mask, n, mats, lit, size=(2, 9), tall=4):
        """Machinery blocks standing on the deck inside mask."""
        ok = np.argwhere(self.inset(mask, 2))
        if len(ok) == 0:
            return
        h = self.h()
        for k in range(n):
            i, j = ok[self.rng.integers(len(ok))]
            a, b = self.rng.integers(size[0], size[1], 2)
            s = np.s_[i:i + a, j:j + b]
            if not mask[s].all():
                continue
            base = int(h[s].min())
            t = base + int(self.rng.integers(1, tall + 1))
            self.g[s][:, :, base:t] = V.M[mats[k % len(mats)]]
            if k % 4 == 0 and a > 2 and b > 2:
                self.g[i + 1:i + a - 1, j + 1, t - 1] = V.M[lit]

    def ports(self, rows, only, lit, dim, every=3):
        """Lit windows on every outer side wall at the given layers."""
        solid = self.g > 0
        want = np.isin(self.g, [V.M[o] for o in only])
        for z in rows:
            s = np.pad(solid[:, :, z], 1)
            edge = solid[:, :, z] & want[:, :, z] & ~(s[1:-1, 2:] & s[1:-1, :-2] & s[2:, 1:-1] & s[:-2, 1:-1])
            r = self.rng.random(edge.shape)
            on = edge & (np.mod(np.floor(self.x + self.y), every) != 0)
            self.g[on & (r < 0.3), z] = V.M[lit]
            self.g[on & (r >= 0.3) & (r < 0.7), z] = V.M[dim]

    def gun(self, cx, cy, r, look, a):
        """A heavy battery: stepped drum, armoured house, twin long barrels."""
        hull, dark, trim, glow = look
        z = int(self.h()[self.disc(cx, cy, r)].max())
        self.slab(self.disc(cx, cy, r + 1.5), z - 1, z + 1, dark)
        self.slab(self.disc(cx, cy, r), z, z + 4, hull, rim=trim)
        u = (self.x - cx) * np.cos(a) + (self.y - cy) * np.sin(a)
        v = -(self.x - cx) * np.sin(a) + (self.y - cy) * np.cos(a)
        self.slab((np.abs(u) < r * 0.75) & (np.abs(v) < r * 0.6), z + 4, z + 6, hull, top=trim)
        for o in (-1, 1):
            bar = np.abs(v - o * r * 0.38) < 1.0
            self.slab(bar & (u > r * 0.5) & (u < r * 2.5), z + 3, z + 5, dark)
            self.slab(bar & (u > r * 2.3) & (u < r * 2.5), z + 3, z + 5, glow)
        self.m.anchor("gun", cx, cy)

    def bells(self, x0, spots, dark, ring, hot):
        """Engine bells facing -x: a dark drum with a glowing bore."""
        gx, gy, gz = self.m._grid()
        self.map["engines"] = [[round(-cy * self.wu, 1), round(cz * self.wu, 1), r] for cy, cz, r in spots]
        for cy, cz, r in spots:
            d = np.hypot(gy - cy, gz - cz)
            for a, b, r0, r1, mat in ((0, 12, 0, 1, dark), (0, 5, 0, 0.8, ring), (0, 3, 0, 0.55, hot)):
                self.g[np.broadcast_to((gx > x0 + a) & (gx < x0 + b) & (d >= r * r0) & (d < r * r1), self.g.shape)] = V.M[mat]
            self.m.anchor("engine", x0, cy)

    def export(self, name):
        n = self.g.shape[0] // PIECE
        top = self.m.data_map(0)
        for k in range(n):
            part = self.g[k * PIECE:(k + 1) * PIECE]
            H, W = self.g.shape[1] + 2, PIECE + 2
            # the empty layers above a piece only cost rays
            depth = int(np.nonzero(part.any(axis=(0, 1)))[0].max()) + 1
            out = np.zeros((H, W * (1 + depth), 4), np.uint8)
            # the data map runs a column into its neighbours, so no edge is lit at a joint
            for c in range(W):
                i = k * PIECE + c - 1
                if 0 <= i < self.g.shape[0]:
                    out[1:-1, c] = top[:, i]
            for z in range(depth):
                s = part[:, :, z].T[::-1]
                out[1:-1, W * (1 + z) + 1:W * (2 + z) - 1, 0] = s
                out[1:-1, W * (1 + z) + 1:W * (2 + z) - 1, 3] = np.where(s > 0, 255, 0)
            Image.fromarray(out, "RGBA").save(os.path.join(V.OUT, "%s_%d.png" % (name, k)))
            off = (k - (n - 1) / 2.0) * PIECE * V.VOXEL
            anchors = {}
            for key, pts in self.m.anchors.items():
                here = [[round(p[0] - off, 2), p[1]] for p in pts if abs(p[0] - off) <= PIECE * V.VOXEL / 2]
                if here:
                    anchors[key] = here
            man = {"name": "%s_%d" % (name, k), "voxel": V.VOXEL, "w": W, "h": H, "pad": 1, "depth": depth,
                   "volume_atlas": True, "fine": self.fine, "piece": k, "pieces": n, "anchors": anchors, "parts": {}}
            with open(os.path.join(V.OUT, "%s_%d.json" % (name, k)), "w") as f:
                json.dump(man, f, indent=1)
        print(name, self.g.shape, n, "pieces")

    def write_map(self, name, core, trench, half, deck):
        """trench: from its mouth at the bow to the reactor, voxels along x."""
        out = dict(self.map, pieces=self.g.shape[0] // PIECE, piece=round(PIECE * self.wu, 1), core=[round(core * self.wu, 1), 0],
                   trench=[round(trench * self.wu, 1), round(core * self.wu, 1)], half=round(half * self.wu, 1), deck=round(deck * self.wu, 1), length=round(self.g.shape[0] * self.wu, 1))
        with open(os.path.join(V.OUT, name + ".json"), "w") as f:
            json.dump(out, f, indent=1)

    def torn(self, seed):
        """Every piece torn off its neighbours: ragged ends with the decks
        inside showing, hot along the break."""
        rng = np.random.default_rng(seed)
        out = Big(*self.g.shape, seed)
        out.fine, out.wu = self.fine, self.wu
        out.g[:] = self.g
        n = self.g.shape[0] // PIECE
        sy, sz = self.g.shape[1:]
        for k in range(1, n):
            for way in (-1, 1):
                # how far the tear eats in, over the cross-section
                c = rng.uniform(1, 15, (sy // 10 + 2, sz // 8 + 2))
                eat = np.kron(c, np.ones((10, 8)))[:sy, :sz]
                for _ in range(3):
                    eat = (eat + np.roll(eat, 1, 0) + np.roll(eat, -1, 0) + np.roll(eat, 1, 1) + np.roll(eat, -1, 1)) / 5
                for d in range(26):
                    i = k * PIECE + (d if way > 0 else -1 - d)
                    row = out.g[i]
                    solid = row > 0
                    row[solid & (d < eat)] = 0
                    left = solid & (d >= eat)
                    inside = left & (d < eat + 9)
                    z = np.arange(sz)[None, :]
                    yy = np.arange(sy)[:, None]
                    hole = inside & (np.mod(z, 7) > 1) & (np.mod(yy, 13) > 1) & (z < out.h_at(i)[:, None] - 2)
                    row[inside] = V.M["gunmetal2"]
                    row[hole & (d < eat + 7)] = 0
                    edge = left & (d < eat + 1.5)
                    r = blotch(rng, row.shape, 4)
                    row[edge & (row > 0) & (r < 0.45)] = V.M["ember"]
                    row[edge & (row > 0) & (r < 0.14)] = V.M["furnace"]
                    row[hole & (d >= eat + 7)] = V.M["window_dim"]
        lit = np.isin(out.g, [V.M[m] for m in GLOWS])
        out.g[lit & (rng.random(out.g.shape) < 0.75)] = V.M["dark"]
        return out

    def h_at(self, i):
        occ = self.g[i] != 0
        return np.where(occ.any(axis=1), occ.shape[1] - np.argmax(occ[:, ::-1], axis=1), 0)


GLOWS = ("teal_glow", "teal_glow_dim", "red_glow", "red_glow_dim", "green_glow", "green_glow_dim", "lamp_white", "concord_ring", "vharr_ring", "rust_ring",
         "engine_hot")
CON = ("ivory", "gunmetal", "gold", "teal_glow")
RUS = ("olive", "hazard_k", "ochre", "green_glow")
VHA = ("red", "gunmetal2", "red2", "red_glow")


def concord():
    """A spear of a hull: long prow, a lit trench down its spine, crescent
    wings amidships, a temple of spires and three halo rings at the stern."""
    b = Big(600, 220, 78, 5)
    x, y = b.x, b.y
    ay = np.abs(y)
    # half width along the hull
    w = np.interp(x, [-292, -262, -200, -120, 0, 110, 230, 292], [30, 44, 52, 50, 46, 36, 20, 3])
    keel = (ay < w - 5) & (np.abs(x) < 292)
    hull = (ay < w) & (np.abs(x) < 292)
    b.slab(keel, 0, 5, "gunmetal2")
    b.slab(hull, 5, 17, "ivory", rim="gold")
    b.slab(hull & ~b.inset(hull, 1), 9, 10, "gold2")
    # crescent wings
    for s in (1, -1):
        yy = y * s
        c = -70 - ((yy - 40) / 62.0) ** 2 * 85          # centre line sweeps aft
        ww = np.interp(yy, [36, 60, 106], [44, 30, 2])
        wing = (yy > 36) & (yy < 107) & (np.abs(x - c) < ww)
        b.slab(wing, 6, 14, "ivory", rim="gold")
        b.slab(wing & (np.abs(x - c) < ww * 0.55), 14, 17, "ivory2", rim="gold2")
        slot = wing & (np.abs(x - c) < 2.2) & (yy > 52)
        b.slab(slot, 17, 18, "teal_glow_dim")
        b.top(slot & (np.abs(x - c) < 1), "teal_glow")
        b.greeble(wing & (np.abs(x - c) < ww * 0.5) & (np.abs(x - c) > 4) & (yy < 90), 80, ["gunmetal", "ivory", "steel2"], "teal_glow_dim", tall=3)
        b.plates(wing & (b.h() == 14), "ivory2", "gold2")
    b.plates(hull & b.inset(hull, 2) & (b.h() == 17), "ivory2", "steel")
    # second and third decks, either side of the trench
    trench = ay < 11
    d2 = (ay < w * 0.72) & (x > -250) & (x < 200)
    b.slab(d2, 17, 25, "ivory", rim="gold")
    b.plates(b.inset(d2, 2), "ivory2", "steel", 23, 11)
    d3 = (ay < w * 0.5) & (x > -235) & (x < 110)
    b.slab(d3, 25, 32, "ivory", rim="gold")
    b.plates(b.inset(d3, 2), "ivory2", "steel", 17, 9)
    # machinery galleries along the steps
    b.greeble(d2 & ~d3 & (ay > 13), 520, ["gunmetal", "steel2", "ivory2", "gunmetal2"], "teal_glow_dim", tall=4)
    b.greeble(hull & ~d2 & (x < 170) & (ay > w * 0.76), 420, ["gunmetal", "ivory2", "steel2"], "teal_glow_dim", tall=3)
    b.greeble(d3 & (ay > 14), 260, ["ivory2", "gunmetal", "steel2"], "teal_glow_dim", tall=3)
    # the trench: down to layer 10, dark floor, pipes, lit ribs
    run = trench & (x > -190) & (x < 228) & hull
    b.g[run, 10:] = 0
    b.slab(run, 9, 10, "gunmetal2")
    b.top(run & (np.abs(ay - 6) < 1), "teal_glow_dim")
    b.top(run & (np.mod(x, 24) < 2), "gold2")
    b.greeble(run & (ay > 8), 200, ["gunmetal", "steel2", "copper"], "teal_glow", size=(1, 5), tall=5)
    b.map["arches"] = [round(k * WU, 1) for k in (165, 100, 20, -45, -125)]
    # reactor well at the end of the trench
    b.g[b.disc(-196, 0, 19), 8:] = 0
    b.slab(b.disc(-196, 0, 19) & ~b.disc(-196, 0, 15), 8, 34, "gunmetal", top="gold")
    b.slab(b.disc(-196, 0, 15), 7, 9, "gunmetal2", top="teal_glow_dim")
    b.slab(b.disc(-196, 0, 8), 8, 16, "teal_glow")
    b.m.anchor("core", -196, 0)
    # temple: tiered bridge towers either side
    for s in (1, -1):
        for (x0, x1, y0, y1, z1) in ((-120, -40, 13, 26, 42), (-108, -58, 14, 24, 50), (-96, -72, 15, 22, 58)):
            r = b.rect(x0, x1, *sorted((y0 * s, y1 * s)))
            b.slab(r, 32, z1, "ivory", rim="gold")
        for px, top in ((-114, 60), (-90, 76), (-78, 72), (-50, 62)):
            t = b.disc(px, 19 * s, 2.2)
            b.slab(t, 40, top, "gold2")
            b.slab(b.disc(px, 19 * s, 1.2), top - 5, top + 1, "teal_glow")
    # three halo rings standing across the stern
    gx, gy, gz = b.m._grid()
    for cx, ro in ((-262, 34), (-240, 42), (-216, 36)):
        cz = 24
        lean = gx - cx - (gz - cz) * 0.35
        d = np.hypot(gy / 1.35, gz - cz)
        ring = (np.abs(lean) < 3.6) & (d < ro) & (d > ro - 6)
        b.g[ring] = V.M["ivory"]
        b.g[(np.abs(lean) < 4.6) & (d < ro - 5) & (d > ro - 6.5)] = V.M["teal_glow"]
        seg = np.mod(np.arctan2(gz - cz, gy / 1.35) * 12 / np.pi, 2) < 0.4
        b.g[(np.abs(lean) < 4.6) & (d < ro + 0.6) & (d > ro - 6) & seg] = V.M["gold"]
    # hangar mouths low on the flanks
    for s in (1, -1):
        for hx in (92,):
            r = b.rect(hx, hx + 26, *sorted(((np.interp(hx + 26, [0, 110], [46, 36]) - 9) * s, 60 * s))) & hull
            b.g[r, 7:15] = 0
            b.slab(r, 6, 7, "teal_glow_dim")
            b.top(r & (np.mod(x, 5) < 1), "lamp_white")
            b.m.anchor("bay", hx + 13, 44 * s)
    # batteries
    for s in (1, -1):
        for gx0, gy0, r in ((-20, 32, 5), (12, 31, 5), (150, 18, 4), (-126, 38, 5), (-184, 37, 5)):
            b.gun(gx0, gy0 * s, r, CON, 0.95 * s)
        b.seat("guns", 112, 26 * s, 9)
        b.seat("guns", -156, 36 * s, 10)
        b.seat("bays", 62, 32 * s, 11)
    b.ports([7, 11, 13, 20, 22, 28, 30, 36, 39, 45, 48, 54], ("ivory", "ivory2"), "teal_glow", "teal_glow_dim")
    b.bells(-300, [(0, 12, 11), (22, 11, 9), (-22, 11, 9), (38, 9, 6), (-38, 9, 6)], "gunmetal", "concord_ring", "engine_hot")
    b.write_map("vx_titan_concord", -196, 228, 11, 32)
    return b


def vharr():
    """A hunting beast of a ship: scaled red back, a ridge of spine blades,
    great claws reaching forward and a burning reactor eye."""
    b = Big(600, 240, 86, 9)
    x, y = b.x, b.y
    ay = np.abs(y)
    w = np.interp(x, [-290, -250, -190, -100, 0, 90, 170, 230], [26, 48, 56, 48, 54, 42, 26, 12])
    w = w + 2.5 * np.sin(x / 9.0)
    hull = (ay < w) & (x > -290) & (x < 230)
    b.slab(hull, 0, 14, "gunmetal2", top="gunmetal", rim="dark")
    # ribbed dorsal shell in rising steps
    for f, z in ((0.82, 21), (0.62, 28), (0.42, 34)):
        s = (ay < w * f) & (x > -262) & (x < 175 * f + 60)
        b.slab(s, 13, z, "gunmetal2", top="gunmetal", rim="dark")
    # overlapping scales: rows of raised crescent plates down each flank
    for s in (1, -1):
        yy = y * s
        for band, (f0, f1) in enumerate(((0.86, 0.99), (0.64, 0.81), (0.44, 0.61), (0.30, 0.41))):
            for k, x0 in enumerate(range(-262, 200, 17)):
                u = x - x0 - (band % 2) * 8 + (yy - w * f0) * 0.35
                p = (u > 0) & (u < 15) & (yy > w * f0) & (yy < w * f1) & hull & (x < 190)
                h = b.h()
                i, j = np.nonzero(p)
                if len(i) == 0:
                    continue
                t = 1 + (u[i, j] < 6).astype(int)        # each plate lifts at its front edge
                for q in range(2):
                    on = t > q
                    b.g[i[on], j[on], h[i[on], j[on]] + q] = V.M["red2" if (k + band) % 3 == 0 else "red"]
                edge = p & (u > 13.6)
                b.top(edge, "red_dark")
        b.greeble((yy > w * 0.81) & (yy < w * 0.87) & hull & (x < 180), 220, ["gunmetal2", "dark", "gunmetal"], "red_glow_dim", size=(1, 5), tall=4)
        b.greeble((yy > w * 0.60) & (yy < w * 0.65) & hull & (x < 150), 160, ["gunmetal2", "dark"], "red_glow", size=(1, 4), tall=4)
    # the spine: a molten seam with tall raked blades
    seam = (ay < 11) & (x > -180) & (x < 168)
    b.g[seam, 14:] = 0
    b.slab(seam, 13, 15, "dark")
    b.top(seam & (np.mod(x + ay * 1.5, 16) < 3), "red_dark")
    b.top(seam & (np.abs(ay - 7) < 1.2), "red_glow_dim")
    b.top(seam & (ay < 1.6) & (np.mod(x, 9) < 6), "red_glow")
    b.greeble(seam & (ay > 8), 170, ["gunmetal2", "dark", "red2"], "red_glow", size=(1, 5), tall=6)
    b.map["arches"] = [round(k * WU, 1) for k in (128, 66, 4, -58, -120)]
    gx, gy, gz = b.m._grid()
    for cx, ht in ((132, 26), (96, 36), (56, 46), (12, 52), (-34, 50), (-80, 44), (-126, 36)):
        t = (gz - 28) / ht
        front = cx - np.clip(t, 0, 1) ** 1.5 * 34
        half = 13 * np.clip(1 - t, 0, 1) ** 0.7
        fin = (t >= 0) & (t <= 1) & (np.abs(gx - front) < half) & (np.abs(np.abs(gy) - 14.5) < 2.2 - t)
        b.g[np.broadcast_to(fin, b.g.shape)] = V.M["red2"]
        b.g[np.broadcast_to(fin & (gx > front + half - 3), b.g.shape)] = V.M["red"]
        b.g[np.broadcast_to(fin & (np.abs(gx - front) < 1) & (np.mod(gz, 5) < 3), b.g.shape)] = V.M["red_glow"]
    # reactor eye aft
    e = (-206, 0)
    b.g[b.disc(*e, 31), 12:] = 0
    b.slab(b.disc(*e, 31), 10, 38, "dark", top="red2")
    b.slab(b.disc(*e, 27), 10, 42, "gunmetal2", top="red", rim="red_dark")
    b.g[b.disc(*e, 20), 24:] = 0
    b.slab(b.disc(*e, 20), 22, 25, "red_glow_dim")
    b.slab(b.disc(*e, 14), 24, 30, "dark", top="red2")
    b.slab(b.disc(*e, 9), 26, 29, "red_glow")
    ang = np.arctan2(y, x - e[0])
    b.slab(b.disc(*e, 30) & ~b.disc(*e, 13) & (np.mod(ang * 4 / np.pi, 1) < 0.16), 30, 44, "red", top="red2")
    b.m.anchor("core", *e)
    # claws: three pairs, the front pair reaching past the prow
    for root, ctrl, tip, r0, z0, z1 in (((120, 30), (190, 112), (292, 46), 15, 12, 6), ((20, 48), (40, 126), (150, 104), 15, 12, 4),
                                        ((-120, 46), (-150, 122), (-40, 112), 14, 13, 4), ((-230, 44), (-290, 96), (-286, 116), 13, 14, 6)):
        t = np.linspace(0, 1, 260)
        px = (1 - t) ** 2 * root[0] + 2 * t * (1 - t) * ctrl[0] + t * t * tip[0]
        py = (1 - t) ** 2 * root[1] + 2 * t * (1 - t) * ctrl[1] + t * t * tip[1]
        d = np.full(x.shape, 1e9)
        tt = np.zeros(x.shape)
        for a, bx, by in zip(t, px, py):
            q = np.hypot(x - bx, ay - by)
            near = q < d
            d[near] = q[near]
            tt[near] = a
        rad = r0 * (1 - tt) ** 0.75 + 0.8
        z = (z0 + (z1 - z0) * tt).astype(int)
        for lift, f, mat in ((0, 1.0, "red_dark"), (3, 1.0, "red2"), (6, 0.72, "red"), (9, 0.4, "red2")):
            on = d < rad * f
            i, j = np.nonzero(on & (z + lift < 80))
            for q in range(3):
                b.g[i, j, z[i, j] + lift + q] = V.M[mat]
        on = d < rad
        b.top(on & (np.mod(tt * 22, 1) < 0.1), "dark")
        b.top((d < 1.2) & (tt > 0.1) & (tt < 0.85) & (np.mod(tt * 44, 1) < 0.6), "red_glow")
    # the lance in its jaw
    b.slab((ay < 7) & (x > 150) & (x < 262), 8, 20, "gunmetal2", top="gunmetal", rim="dark")
    b.slab((ay < 3) & (x > 190) & (x < 284), 13, 19, "dark")
    b.slab((ay < 4.5) & (x > 190) & (x < 284) & (np.mod(x, 14) < 4), 12, 21, "red2")
    b.slab((ay < 3) & (x > 278) & (x < 288), 13, 19, "red_glow")
    b.m.anchor("lance", 288, 0)
    for s in (1, -1):
        for gx0, gy0, r in ((62, 32, 5), (-14, 36, 5), (-88, 34, 5), (128, 21, 4)):
            b.gun(gx0, gy0 * s, r, VHA, 0.9 * s)
        b.seat("guns", 92, 28 * s, 9)
        b.seat("guns", -128, 36 * s, 10)
        b.seat("bays", 24, 36 * s, 11)
    b.ports([4, 8, 11, 17, 19, 24, 26, 31], ("gunmetal2",), "red_glow", "red_glow_dim", every=4)
    b.bells(-300, [(0, 14, 13), (27, 12, 10), (-27, 12, 10), (44, 8, 6), (-44, 8, 6)], "gunmetal2", "vharr_ring", "red_glow")
    b.write_map("vx_titan_vharr", -206, 168, 11, 34)
    return b


def rust():
    """A scrap-built siege barge: a slab of patched armour with four great
    bow guns, chimneys, cranes, draped banners and a salvage ring aft."""
    b = Big(600, 240, 84, 14)
    x, y = b.x, b.y
    ay = np.abs(y)
    # half width: blocky steps, not a curve; the two flanks don't match
    wt = np.select([x > 214, x > 150, x > 40, x > -60, x > -170], [22, 38, 47, 58, 50], 60)
    wb = np.select([x > 224, x > 130, x > 66, x > -90, x > -190], [24, 41, 50, 55, 46], 62)
    w = np.where(y > 0, wt, wb)
    hull = (ay < w) & (x > -286) & (x < 244)
    b.slab((ay < w - 4) & (x > -286) & (x < 240), 0, 4, "gunmetal")
    b.slab(hull, 4, 16, "olive2", top="olive", rim="ochre2")
    patch = b.inset(hull, 2)
    for k in range(520):                              # patchwork plating
        cx, cy = b.rng.uniform(-284, 240), b.rng.uniform(-60, 60)
        r = b.rect(cx, cx + b.rng.integers(6, 24), cy, cy + b.rng.integers(5, 14)) & patch
        b.top(r, ["olive", "rusty", "ochre2", "gunmetal", "olive2", "rust_streak", "opt_iron"][k % 7])
    for f, z0, z1, x0, x1 in ((0.76, 16, 24, -262, 196), (0.52, 24, 33, -240, 120)):
        d = (ay < w * f) & (x > x0) & (x < x1)
        b.slab(d, z0, z1, "olive2" if z0 == 16 else "rusty", top="olive", rim="hazard_k")
        for k in range(330):
            cx, cy = b.rng.uniform(x0, x1), b.rng.uniform(-46, 46)
            r = b.rect(cx, cx + b.rng.integers(5, 20), cy, cy + b.rng.integers(4, 11)) & b.inset(d, 1)
            b.top(r, ["olive", "rusty", "ochre2", "gunmetal", "ochre", "olive2", "opt_iron"][k % 7])
    b.greeble(hull & (ay > w * 0.78), 420, ["gunmetal", "rusty", "opt_iron", "ochre2"], "green_glow_dim", size=(2, 8), tall=6)
    b.greeble((ay < w * 0.75) & (ay > w * 0.54) & (x > -255) & (x < 190), 460, ["rusty", "gunmetal", "olive", "hazard_k"], "green_glow_dim", size=(2, 9), tall=6)
    b.greeble((ay < w * 0.5) & (ay > 14) & (x > -235) & (x < 115), 260, ["rusty", "gunmetal2", "ochre2"], "green_glow", size=(2, 7), tall=6)
    # the slag trench: a molten channel between catwalks
    run = (ay < 11) & (x > -182) & (x < 208)
    b.g[run, 10:] = 0
    b.slab(run, 8, 10, "gunmetal2")
    b.top(run & (ay < 4.5), "ember")
    flow = np.sin(x * 0.31 + np.sin(y * 1.7) * 2) + np.sin(x * 0.13 + y)
    b.top(run & (ay < 4) & (flow > 0.35), "furnace")
    b.top(run & (ay < 3) & (flow > 1.15), "molten")
    b.top(run & (np.abs(ay - 6) < 1) & (np.mod(x, 8) < 4), "hazard")
    b.greeble(run & (ay > 8), 210, ["pipe", "rusty", "gunmetal"], "green_glow", size=(1, 6), tall=7)
    b.map["arches"] = [round(k * WU, 1) for k in (160, 92, 24, -44, -118)]
    # furnace well
    b.g[b.disc(-202, 0, 21), 8:] = 0
    b.slab(b.disc(-202, 0, 21) & ~b.disc(-202, 0, 16), 6, 36, "opt_iron", top="hazard")
    b.top(b.disc(-202, 0, 21) & ~b.disc(-202, 0, 16) & (np.mod(np.arctan2(y, x + 202) * 10 / np.pi, 2) < 1), "hazard_k")
    b.slab(b.disc(-202, 0, 16), 6, 12, "ember", top="furnace")
    b.slab(b.disc(-202, 0, 8), 11, 14, "molten")
    # chimneys
    for cx, cy, r, z in ((-150, 26, 7, 70), (-168, 34, 5, 60), (-150, -27, 6, 64), (-104, -24, 5, 56), (-240, 34, 6, 58), (-246, -32, 7, 66)):
        b.slab(b.disc(cx, cy, r + 2), 24, 38, "gunmetal")
        b.slab(b.disc(cx, cy, r), 24, z, "rusty")
        for q in range(42, z, 9):
            b.g[b.disc(cx, cy, r + 0.8), q:q + 2] = V.M["ochre2"]
        b.slab(b.disc(cx, cy, r + 1) & ~b.disc(cx, cy, r - 2), z - 2, z + 1, "hazard_k")
        b.g[b.disc(cx, cy, r - 2), z - 6:] = 0
        b.slab(b.disc(cx, cy, r - 2), z - 8, z - 6, "ember", top="furnace")
    # bridge tower to one side, lit windows all round
    for x0, x1, y0, y1, z0, z1, m in ((-70, -14, 14, 32, 33, 50, "olive2"), (-62, -22, 16, 30, 50, 61, "rusty"), (-54, -32, 18, 28, 61, 68, "olive2")):
        b.slab(b.rect(x0, x1, y0, y1), z0, z1, m, top="olive", rim="ochre")
    b.slab(b.disc(-43, 23, 2), 68, 82, "steel2")
    b.slab(b.disc(-43, 23, 1.5), 79, 83, "green_glow")
    # crane arms over the other flank
    for cx in (-6, 74):
        b.slab(b.rect(cx, cx + 8, -34, -26), 24, 58, "ochre2")
        arm = b.rect(cx + 1, cx + 7, -78, -20)
        b.slab(arm, 56, 60, "ochre", top="ochre2")
        b.g[arm & (np.mod(y, 7) < 3), 57:59] = 0
        b.slab(b.rect(cx + 3.5, cx + 4.6, -75, -73.5), 26, 57, "dark")
        b.slab(b.rect(cx - 3, cx + 11, -80, -68), 14, 26, "red2" if cx < 0 else "banner", top="hazard_k")
    # banners draped over both flanks
    for cx, s, cloth in ((-104, 1, "banner"), (-70, -1, "red2"), (14, 1, "banner"), (120, -1, "ochre")):
        yy = y * s
        ban = (np.abs(x - cx) < 11) & (yy > 27) & (yy < w + 1)
        h = b.h()
        i, j = np.nonzero(ban)
        b.g[i, j, np.minimum(h[i, j] + 1, 83)] = V.M[cloth]
        b.g[i, j, np.minimum(h[i, j], 83)] = V.M[cloth]
        side = (np.abs(x - cx) < 11) & (yy >= w) & (yy < w + 1.6)
        b.slab(side, 5, 18, cloth)
        b.top(ban & (np.abs(np.abs(x - cx) - 9) < 1), "ochre2")
        b.top(ban & (np.hypot(x - cx, yy - 40) < 5) & (np.hypot(x - cx, yy - 40) > 2.5), "stencil")
    # the salvage ring across the stern
    gx, gy, gz = b.m._grid()
    lean = gx + 256 - (gz - 26) * 0.5
    d = np.hypot(gy / 1.7, gz - 26)
    ring = (np.abs(lean) < 6) & (d < 47) & (d > 38)
    b.g[np.broadcast_to(ring, b.g.shape)] = V.M["ochre2"]
    seg = np.mod(np.arctan2(gz - 26, gy / 1.7) * 9 / np.pi, 2)
    b.g[np.broadcast_to(ring & (seg < 0.5), b.g.shape)] = V.M["hazard_k"]
    b.g[np.broadcast_to((np.abs(lean) < 7) & (d < 48) & (d > 46) & (seg > 1.1) & (seg < 1.3), b.g.shape)] = V.M["green_glow"]
    # four great bow guns: long barrels past the prow
    for cy, cz in ((16, 24), (-16, 24), (28, 13), (-28, 13)):
        r2 = np.hypot(gy - cy, gz - cz)
        for x0, x1, rad, mat in ((130, 200, 8, "opt_iron"), (196, 292, 4.6, "gunmetal"), (206, 212, 6, "ochre"), (236, 242, 6, "ochre"), (270, 292, 6.2, "hazard_k")):
            b.g[np.broadcast_to((gx > x0) & (gx < x1) & (r2 < rad), b.g.shape)] = V.M[mat]
        b.g[np.broadcast_to((gx > 288) & (gx < 293) & (r2 < 3.2), b.g.shape)] = V.M["green_glow"]
    b.slab((ay < 44) & (x > 196) & (x < 206), 4, 30, "rusty", top="hazard")
    b.top((ay < 44) & (x > 196) & (x < 206) & (np.mod(x + y, 8) < 4), "hazard_k")
    for s in (1, -1):
        for gx0, gy0, r in ((56, 40, 5), (-86, 42, 5), (-120, 40, 5), (172, 30, 4)):
            b.gun(gx0, gy0 * s, r, RUS, 0.8 * s)
        b.seat("guns", 110, 32 * s, 9)
        b.seat("guns", -212, 42 * s, 10)
        b.seat("bays", 28, 40 * s, 11)
    b.ports([6, 9, 12, 19, 21, 27, 30, 37, 41, 45, 54, 57, 64], ("olive2", "rusty", "olive"), "green_glow", "green_glow_dim", every=4)
    b.bells(-298, [(0, 14, 13), (28, 12, 11), (-28, 12, 11), (48, 9, 7), (-48, 9, 7)], "hazard_k", "rust_ring", "green_glow")
    b.write_map("vx_titan_rust", -202, 208, 11, 33)
    return b


# ---------------------------------------------------------------- the parts

MATS = {
    "concord": ("ivory", "ivory2", "gunmetal", "gold", "teal_glow", "teal_glow_dim"),
    "vharr": ("red", "red2", "gunmetal2", "red_dark", "red_glow", "red_glow_dim"),
    "rust": ("olive", "rusty", "hazard_k", "ochre", "green_glow", "green_glow_dim"),
}


def save(m, name, anchors=True):
    """A part as one ordinary sprite at the titans' voxel size."""
    img = m.volume_atlas()
    Image.fromarray(img, "RGBA").save(os.path.join(V.OUT, name + ".png"))
    man = {"name": name, "voxel": V.VOXEL, "w": m.sx + 2, "h": m.sy + 2, "pad": 1, "depth": m.sz, "volume_atlas": True,
           "fine": FINE, "anchors": m.anchors if anchors else {}, "parts": {}}
    with open(os.path.join(V.OUT, name + ".json"), "w") as f:
        json.dump(man, f, indent=1)


def burnt(b, seed, floor=5):
    """What is left of a part: bitten down, charred, still hot."""
    rng = np.random.default_rng(seed)
    x, y = b.x, b.y
    a = np.arctan2(y, x)
    r = np.hypot(x, y)
    bite = np.interp(a, np.linspace(-np.pi, np.pi, 17), rng.uniform(0.35, 1.0, 17)) * r.max() * 0.62
    keep = np.clip(floor + (r - bite) * 1.3 + rng.uniform(-1, 1, x.shape) * 2, 2, b.g.shape[2]).astype(int)
    b.g[np.arange(b.g.shape[2])[None, None, :] >= keep[:, :, None]] = 0
    b.g[np.isin(b.g, [V.M[m] for m in GLOWS])] = V.M["dark"]
    b.g[(b.g > 0) & (blotch(rng, b.g.shape, 3) < 0.62)] = V.M["soot"]
    b.top((r < bite * 1.05) & (blotch(rng, x.shape, 2) < 0.22), "ember")
    b.top((r < bite * 0.5) & (blotch(rng, x.shape, 2) < 0.3), "furnace")
    b.greeble(r < bite, 26, ["gunmetal2", "rusty", "soot"], "ember", size=(1, 4), tall=5)
    return b


def part_gun(f):
    """Twin heavy barrels on an armoured, stepped house; muzzles at +x."""
    hull, hull2, dark, trim, glow, dim = MATS[f]
    b = Big(56, 30, 20, 3)
    x, y = b.x + 10, b.y
    d = np.hypot(x, y)
    b.slab(d < 11, 0, 3, dark, top=trim)
    b.slab(d < 9.5, 3, 5, dark)
    house = (np.abs(y) < 9 - np.clip(x - 2, 0, 9) * 0.45) & (x > -10) & (x < 9)
    b.slab(house, 5, 12, hull, rim=trim)
    b.slab(b.inset(house, 3) & (x < 5), 12, 15, hull2, rim=trim)
    b.slab((np.abs(y) < 1.6) & (x > -8) & (x < 1), 15, 16, dim)
    b.top((np.abs(np.abs(y) - 6) < 1) & house & (np.mod(x, 4) < 2), hull2)
    for s in (1, -1):
        u = np.abs(y - 4.2 * s)
        b.slab((u < 2.4) & (x > 5) & (x < 15), 6, 12, dark)
        b.slab((u < 1.4) & (x > 12) & (x < 36), 7, 11, "gunmetal" if f != "rust" else "opt_iron")
        for k in (16, 22, 28):
            b.slab((u < 2.2) & (x > k) & (x < k + 2.2), 6, 12, trim)
        b.slab((u < 2.4) & (x > 32) & (x < 37), 6, 12, dark)
        b.slab((u < 1.2) & (x > 34) & (x < 37.6), 8, 11, glow)
        b.m.anchor("muzzle", 27.5, 4.2 * s)
    if f == "vharr":
        for s in (1, -1):
            for k in range(4):
                b.slab((np.abs(y - s * (9.5 + k)) < 1) & (np.abs(x + 6 + k * 2.4) < 2), 6 + k, 12 + k, "red2")
    if f == "rust":
        b.slab((np.abs(y + 6) < 2) & (np.abs(x + 5) < 3), 12, 18, "ochre2", top="hazard")
    b.ports([7, 9], (hull,), glow, dim)
    return b


def part_bay(f):
    """A launch hangar: an armoured box with a lit deck and an open mouth
    towards -y (outboard), landing lights, a control cab."""
    hull, hull2, dark, trim, glow, dim = MATS[f]
    b = Big(48, 40, 22, 4)
    x, y = b.x, b.y
    ax = np.abs(x)
    b.slab((ax < 21) & (y > -18) & (y < 15), 0, 3, dark)
    b.slab((ax < 16) & (y > -19) & (y < 10), 2, 4, "deck")
    b.top((ax < 16) & (y < 10) & (np.abs(ax - 14) < 1) & (np.mod(y, 4) < 2), "lamp_white")
    b.top((ax < 1) & (y < 8) & (np.mod(y, 6) < 3), trim)
    b.top((ax < 13) & (np.abs(y + 4) < 7) & (np.mod(x + y, 9) < 0.9), dim)
    for s in (1, -1):
        b.slab((np.abs(x - 19 * s) < 3.2) & (y > -14) & (y < 15), 3, 14, hull, rim=trim)
        b.slab((np.abs(x - 19 * s) < 2) & (y > -18) & (y < -13), 3, 9, hull2, rim=trim)
    b.slab((ax < 22) & (y > 6) & (y < 16), 3, 17, hull, rim=trim)
    b.slab((ax < 15.5) & (y > 5) & (y < 7), 4, 14, glow)
    for k in (-10, 0, 10):                            # roof ribs over the deck
        b.slab((np.abs(x - k) < 1.4) & (y > -9) & (y < 8), 13, 15, hull2, top=trim)
    b.slab((np.abs(x + 11) < 6) & (y > 8) & (y < 15), 17, 21, hull2, rim=trim)
    b.ports([6, 9, 12, 18], (hull, hull2), glow, dim)
    return b


def part_core(f):
    """The reactor's armoured lid: eight petals round a glowing eye."""
    hull, hull2, dark, trim, glow, dim = MATS[f]
    b = Big(38, 38, 16, 5)
    x, y = b.x, b.y
    d = np.hypot(x, y)
    a = np.mod(np.arctan2(y, x) * 4 / np.pi, 1)
    b.slab(d < 17, 0, 4, dark)
    for r, z in ((17, 6), (13.5, 8), (10, 10)):
        b.slab((d < r) & (a > 0.08) & (a < 0.92), 3, z, hull if z != 8 else hull2, rim=trim)
    b.slab((d < 5.5), 3, 12, dark, top=trim)
    b.slab((d < 3.6), 11, 14, glow)
    b.top((d > 5.5) & (d < 17) & ((a < 0.08) | (a > 0.92)), dim)
    return b


def part_core_x(f):
    """Lid blown off: the bare reactor, white hot in a torn collar."""
    hull, hull2, dark, trim, glow, dim = MATS[f]
    b = Big(38, 38, 22, 6)
    d = np.hypot(b.x, b.y)
    a = np.arctan2(b.y, b.x)
    jag = 14 + 1.8 * np.sin(a * 7) + 1.2 * np.sin(a * 11 + 1)
    b.slab((d < 18) & (d > jag), 0, 7, "soot", top="ember")
    b.slab(d < 12, 0, 2, dim)
    gx, gy, gz = b.m._grid()
    ball = np.sqrt(gx ** 2 + gy ** 2 + (gz - 9) ** 2)
    b.g[ball < 9] = V.M[glow]
    b.g[ball < 7.5] = V.M["plasma"]
    for k in range(3):
        ring = (np.abs(d - 11) < 1.1) & (np.mod(a * 3 / np.pi + k * 0.0, 1) < 0.7)
        b.slab(ring, 5 + k * 4, 7 + k * 4, trim)
    return b


def part_arch(f):
    """A gate over the trench: two pylons and the span you fly under."""
    hull, hull2, dark, trim, glow, dim = MATS[f]
    b = Big(14, 46, 34, 7)
    x, y = b.x, b.y
    ax, ay = np.abs(x), np.abs(y)
    b.slab((ax < 5) & (np.abs(ay - 17) < 4.5), 0, 24, hull, rim=trim)
    b.slab((ax < 6) & (np.abs(ay - 17) < 5.5), 0, 5, dark)
    b.slab((ax < 1.2) & (np.abs(ay - 17) < 5.2), 6, 22, glow)
    gx, gy, gz = b.m._grid()
    top = 24 + 6 * np.cos(np.clip(gy / 22 * np.pi / 2, -1.57, 1.57))
    span = (np.abs(gx) < 3.4) & (np.abs(gy) < 21) & (gz < top) & (gz > top - 5)
    b.g[np.broadcast_to(span, b.g.shape)] = V.M[hull2]
    b.g[np.broadcast_to(span & (gz > top - 1.4), b.g.shape)] = V.M[trim]
    b.g[np.broadcast_to(span & (np.abs(gx) > 2.4) & (np.mod(gy, 5) < 2) & (gz < top - 2) & (gz > top - 4), b.g.shape)] = V.M[glow]
    if f == "vharr":
        for k in range(9):
            b.slab((ax < 2.4 - k * 0.22) & (np.abs(ay - 17 - k * 0.5) < 1.5), 24 + k, 26 + k, "red")
    if f == "rust":
        b.top((ax < 5) & (np.abs(ay - 17) < 4.5) & (np.mod(x + y, 6) < 3), "hazard")
    return b


def part_gate(f):
    """The bars of light across the trench under an arch."""
    glow = MATS[f][4]
    b = Big(26, 34, 22, 10)
    gx, gy, gz = b.m._grid()
    for x, z in ((-9, 5), (-1, 11), (7, 17), (7, 5)):
        r = np.hypot(gx - x, gz - z)
        b.g[np.broadcast_to(r < 1.9, b.g.shape)] = V.M[glow]
        b.g[np.broadcast_to(r < 0.9, b.g.shape)] = V.M["plasma"]
    return b


def part_shell(f):
    glow = MATS[f][4]
    b = Big(30, 7, 7, 8)
    gx, gy, gz = b.m._grid()
    r = np.hypot(gy, gz - 3.5)
    b.g[r < np.interp(gx, [-15, 6, 14], [0.4, 3.2, 1.0])] = V.M[glow]
    b.g[r < np.interp(gx, [-6, 6, 13], [0.2, 1.9, 0.6])] = V.M["plasma"]
    return b


def part_bomb():
    b = Big(20, 11, 11, 9)
    gx, gy, gz = b.m._grid()
    r = np.hypot(gy, gz - 5.5)
    b.g[(r < np.interp(gx, [-8, -5, 4, 9], [2.4, 3.2, 3.2, 0.6])) & (gx > -8)] = V.M["white"]
    b.g[(r < 3.4) & (np.abs(gx - 1) < 1.2)] = V.M["orange"]
    b.g[(r < 3.4) & (gx > 5)] = V.M["orange2"]
    b.g[np.broadcast_to((gx < -4) & (gx > -10) & (r < 5) & ((np.abs(gy) < 0.8) | (np.abs(gz - 5.5) < 0.8)), b.g.shape)] = V.M["gunmetal"]
    b.g[(r < 2) & (gx < -7) & (gx > -10)] = V.M["engine_hot"]
    return b


def hulk():
    """The forward half of a dead titan: torn open, ribs showing, still hot."""
    b = concord()
    n = Big(240, 220, 78, 33)
    n.g[:] = b.g[300:540]
    x, y = n.x, n.y
    rng = n.rng
    # the break: a ragged edge, ribs beyond it, bites out of the flank
    jag = np.interp(y, np.linspace(-110, 110, 45), rng.uniform(-16, 16, 45))
    cut = x < -70 + jag
    ribs = (np.mod(x, 12) < 2.5) & (x > -112 + jag)
    n.g[cut & ~ribs] = 0
    n.g[cut & ribs, 16:] = 0
    n.g[(cut & ribs)[:, :, None] & (n.g > 0)] = V.M["rusty"]
    for cx, cy, r in ((-20, 38, 26), (40, -30, 18), (70, 16, 13), (-46, -20, 20)):
        bite = np.hypot(x - cx, y - cy) + np.interp(np.arctan2(y - cy, x - cx), np.linspace(-3.2, 3.2, 21), rng.uniform(-6, 6, 21)) < r
        n.g[bite, 9:] = 0
        n.top(bite, "soot")
        n.greeble(bite, 60, ["gunmetal2", "rusty", "steel2"], "ember", size=(1, 5), tall=6)
        n.top(bite & (rng.random(x.shape) < 0.05), "ember")
    lit = np.isin(n.g, [V.M[k] for k in ("teal_glow", "teal_glow_dim", "lamp_white")])
    n.g[lit] = V.M["dark"]
    # scorched in broad patches, not speckled
    coarse = np.kron(rng.random((20, 19)), np.ones((12, 12)))[:x.shape[0], :x.shape[1]]
    for _ in range(14):
        coarse = (coarse + np.roll(coarse, 2, 0) + np.roll(coarse, -2, 0) + np.roll(coarse, 2, 1) + np.roll(coarse, -2, 1)) / 5
    char = coarse + rng.random(x.shape) * 0.08 > 0.55
    n.g[char[:, :, None] & (n.g > 0)] = V.M["soot"]
    n.g[(coarse > 0.46)[:, :, None] & np.isin(n.g, [V.M["ivory"], V.M["ivory2"], V.M["gold"]])] = V.M["grime"]
    hot = (cut ^ (x < -62 + jag)) & (rng.random(x.shape) < 0.35)
    n.top(hot, "ember")
    n.m.anchors.clear()
    return n


def hulk_b():
    """A Swarm titan's stern, long dead: cold, its eye dark."""
    b = vharr()
    n = Big(240, 240, 86, 34)
    n.g[:] = b.g[0:240]
    x, y = n.x, n.y
    rng = n.rng
    jag = np.interp(y, np.linspace(-120, 120, 40), rng.uniform(-18, 18, 40))
    ribs = (np.mod(x, 14) < 3) & (x < 112 + jag)
    cut = x > 66 + jag
    n.g[cut & ~ribs] = 0
    n.g[cut & ribs, 14:] = 0
    n.g[(cut & ribs)[:, :, None] & (n.g > 0)] = V.M["grime"]
    n.g[np.isin(n.g, [V.M[k] for k in GLOWS + ("vharr_ring",)])] = V.M["dark"]
    for cx, cy, r in ((10, 34, 24), (-30, -36, 20), (40, -14, 17)):
        bite = np.hypot(x - cx, y - cy) + np.interp(np.arctan2(y - cy, x - cx), np.linspace(-3.2, 3.2, 21), rng.uniform(-6, 6, 21)) < r
        n.g[bite, 8:] = 0
        n.top(bite, "soot")
        n.greeble(bite, 60, ["gunmetal2", "red_dark", "steel2"], "ember", size=(1, 5), tall=6)
    n.top(rng.random(x.shape) < 0.2, "grime")
    n.top((x > 58 + jag) & ~cut & (rng.random(x.shape) < 0.3), "ember")
    n.m.anchors.clear()
    return n


SHIPS = {"concord": concord, "vharr": vharr, "rust": rust}


def build(name):
    if name == "vx_warhulk":
        hulk().export(name)
    elif name == "vx_warhulk_b":
        hulk_b().export(name)
    elif name == "parts":
        for f in SHIPS:
            save(part_gun(f).m, "vx_tpart_%s_gun" % f)
            save(burnt(part_gun(f), 1).m, "vx_tpart_%s_gun_x" % f, False)
            save(part_bay(f).m, "vx_tpart_%s_bay" % f)
            save(burnt(part_bay(f), 2, 4).m, "vx_tpart_%s_bay_x" % f, False)
            save(part_core(f).m, "vx_tpart_%s_core" % f)
            save(part_core_x(f).m, "vx_tpart_%s_core_x" % f)
            save(part_arch(f).m, "vx_tpart_%s_arch" % f)
            save(part_gate(f).m, "vx_tpart_%s_gate" % f)
            save(part_shell(f).m, "vx_tpart_shell_%s" % f)
        save(part_bomb().m, "vx_tpart_bomb")
        print("parts")
    else:
        b = SHIPS[name]()
        b.export("vx_titan_" + name)
        b.torn(len(name)).export("vx_titan_%s_brk" % name)


if __name__ == "__main__":
    for arg in sys.argv[1:] or list(SHIPS) + ["parts", "vx_warhulk", "vx_warhulk_b"]:
        build(arg)
