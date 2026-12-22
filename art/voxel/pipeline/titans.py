"""War battlefield giants (voxel): ships and structures several times the size
of a fleet's flagship, cut into pieces side by side so each texture stays small
enough for the web build. Run from the repo root:

    python3 art/voxel/pipeline/titans.py [name ...]

vx_titan_concord_N, vx_titan_vharr_N   the two sides' titans, bow at +x
vx_warfort_N                           an orbital fortress
vx_warhulk_N                           a dead titan's broken forward hull

Every piece's manifest carries "fine" (drawn bigger than the ships' voxel),
"piece" and "pieces"; piece i's centre is (i - (pieces - 1) / 2) * PIECE along x.
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402
from PIL import Image  # noqa: E402

import voxlib as V  # noqa: E402

PIECE = 120
FINE = 1.6


class Big:
    """A voxel grid built from 2D masks, quick enough for a 600 long hull."""

    def __init__(self, sx, sy, sz, seed):
        self.m = V.Model(sx, sy, sz)
        self.g = self.m.g
        self.x, self.y = np.broadcast_arrays(*self.m.xy())
        self.rng = np.random.default_rng(seed)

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
                   "volume_atlas": True, "fine": FINE, "piece": k, "pieces": n, "anchors": anchors, "parts": {}}
            with open(os.path.join(V.OUT, "%s_%d.json" % (name, k)), "w") as f:
                json.dump(man, f, indent=1)
        print(name, self.g.shape, n, "pieces")


CON = ("ivory", "gunmetal", "gold", "teal_glow")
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
    for k in range(-170, 200, 62):                       # bridges over it
        br = b.rect(k, k + 6, -13, 13)
        b.slab(br, 24, 27, "gunmetal", top="gold")
    # reactor well at the end of the trench
    b.g[b.disc(-196, 0, 19), 8:] = 0
    b.slab(b.disc(-196, 0, 19) & ~b.disc(-196, 0, 15), 8, 34, "gunmetal", top="gold")
    b.slab(b.disc(-196, 0, 15), 7, 9, "gunmetal2", top="teal_glow_dim")
    b.slab(b.disc(-196, 0, 8), 8, 20, "teal_glow")
    b.slab(b.disc(-196, 0, 8) & ~b.disc(-196, 0, 6), 12, 22, "gold")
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
        for hx in (40, 86):
            r = b.rect(hx, hx + 26, *sorted(((np.interp(hx + 26, [0, 110], [46, 36]) - 9) * s, 60 * s))) & hull
            b.g[r, 7:15] = 0
            b.slab(r, 6, 7, "teal_glow_dim")
            b.top(r & (np.mod(x, 5) < 1), "lamp_white")
            b.m.anchor("bay", hx + 13, 44 * s)
    # batteries
    for s in (1, -1):
        for gx0, gy0, r in ((-20, 32, 6), (22, 30, 6), (64, 27, 5.5), (104, 23, 5), (140, 18, 4.5), (-150, 35, 6), (-180, 36, 6)):
            b.gun(gx0, gy0 * s, r, CON, 0.95 * s)
    b.ports([7, 11, 13, 20, 22, 28, 30, 36, 39, 45, 48, 54], ("ivory", "ivory2"), "teal_glow", "teal_glow_dim")
    b.bells(-300, [(0, 12, 11), (22, 11, 9), (-22, 11, 9), (38, 9, 6), (-38, 9, 6)], "gunmetal", "concord_ring", "engine_hot")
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
        for band, (f0, f1) in enumerate(((0.86, 0.99), (0.64, 0.81), (0.44, 0.61), (0.16, 0.41))):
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
    seam = (ay < 5) & (x > -160) & (x < 150)
    b.g[seam, 30:] = 0
    b.slab(seam, 29, 31, "dark")
    b.top(seam & (ay < 2.5), "red_glow_dim")
    b.top(seam & (ay < 1), "red_glow")
    gx, gy, gz = b.m._grid()
    for cx, ht in ((132, 26), (96, 36), (56, 46), (12, 52), (-34, 50), (-80, 44), (-126, 36)):
        t = (gz - 28) / ht
        front = cx - np.clip(t, 0, 1) ** 1.5 * 34
        half = 13 * np.clip(1 - t, 0, 1) ** 0.7
        fin = (t >= 0) & (t <= 1) & (np.abs(gx - front) < half) & (np.abs(gy) < 2.2 - t)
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
    b.slab(b.disc(*e, 9), 26, 36, "red_glow")
    b.slab(b.disc(*e, 4), 34, 39, "plasma")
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
        for gx0, gy0, r in ((60, 30, 6), (14, 36, 6), (-34, 34, 6), (-84, 32, 6), (-130, 34, 6), (110, 22, 5)):
            b.gun(gx0, gy0 * s, r, VHA, 0.9 * s)
    b.ports([4, 8, 11, 17, 19, 24, 26, 31], ("gunmetal2",), "red_glow", "red_glow_dim", every=4)
    b.bells(-300, [(0, 14, 13), (27, 12, 10), (-27, 12, 10), (44, 8, 6), (-44, 8, 6)], "gunmetal2", "vharr_ring", "red_glow")
    return b


def fort():
    """An orbital fortress: a gun ring joined by eight bastion arms to a
    towering keep."""
    b = Big(360, 360, 96, 21)
    x, y = b.x, b.y
    d = np.hypot(x, y)
    a = np.arctan2(y, x)
    oct_ = d * np.cos(np.mod(a + np.pi / 8, np.pi / 4) - np.pi / 8)
    ring = (oct_ < 158) & (oct_ > 122)
    b.slab(ring, 0, 6, "gunmetal2")
    b.slab(ring, 6, 18, "ivory", rim="gold")
    b.plates(b.inset(ring, 2), "ivory2", "steel")
    inner = (oct_ < 149) & (oct_ > 131)
    b.slab(inner, 18, 25, "ivory", rim="gold")
    b.greeble(b.inset(inner, 1), 500, ["gunmetal", "ivory2", "steel2"], "teal_glow_dim", tall=4)
    b.greeble(ring & ~inner, 260, ["gunmetal", "steel2"], "teal_glow_dim", size=(2, 6), tall=3)
    for k in range(8):
        c = k * np.pi / 4 + np.pi / 8
        u = x * np.cos(c) + y * np.sin(c)
        v = -x * np.sin(c) + y * np.cos(c)
        arm = (u > 40) & (u < 128) & (np.abs(v) < 9)
        b.slab(arm, 4, 15, "gunmetal", top="deck")
        b.slab(arm & (np.abs(v) < 4), 15, 19, "ivory2", rim="gold2")
        b.top(arm & (np.abs(np.abs(v) - 6.5) < 1) & (np.mod(u, 6) < 3), "teal_glow")
        bx, by = 146 * np.cos(c), 146 * np.sin(c)
        bast = b.disc(bx, by, 25)
        b.slab(bast, 2, 26, "ivory", rim="gold")
        b.plates(b.inset(bast, 2), "ivory2", "steel", 15, 11)
        b.slab(b.disc(bx, by, 17), 26, 33, "ivory", rim="gold")
        b.gun(bx, by, 9, CON, c)
    # the keep: stacked octagons, a crown of spires, a shield core
    for r, z0, z1 in ((58, 0, 26), (47, 26, 40), (35, 40, 54), (23, 54, 66)):
        s = oct_ < r
        b.slab(s, z0, z1, "ivory", rim="gold")
        b.plates(b.inset(s, 2), "ivory2", "steel", 17, 11)
        b.greeble(s & (oct_ > r - 9), 150, ["gunmetal", "ivory2", "steel2"], "teal_glow_dim", size=(2, 6), tall=4)
    for k in range(8):
        c = k * np.pi / 4
        b.slab(b.disc(41 * np.cos(c), 41 * np.sin(c), 2.6), 40, 72, "gold2")
        b.slab(b.disc(41 * np.cos(c), 41 * np.sin(c), 1.5), 68, 76, "teal_glow")
    b.slab(b.disc(0, 0, 14), 66, 80, "gunmetal", top="gold")
    b.slab(b.disc(0, 0, 10), 76, 88, "teal_glow_dim")
    b.slab(b.disc(0, 0, 6), 80, 94, "teal_glow")
    b.m.anchor("core", 0, 0)
    b.ports([3, 9, 12, 15, 21, 23, 29, 34, 37, 44, 48, 51, 58, 62], ("ivory", "ivory2", "gunmetal2"), "teal_glow", "teal_glow_dim")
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


MODELS = {"vx_titan_concord": concord, "vx_titan_vharr": vharr, "vx_warfort": fort, "vx_warhulk": hulk}

if __name__ == "__main__":
    for name in sys.argv[1:] or MODELS:
        MODELS[name]().export(name)
