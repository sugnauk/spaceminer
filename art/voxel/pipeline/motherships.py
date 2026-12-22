"""Motherships (voxel): one per war faction, a class above the titans. They
are mobile stations: you fly into their harbour, park and walk aboard. Never
sold and never flown by the player. Run from the repo root:

    python3 art/voxel/pipeline/motherships.py [concord vharr rust]

vx_mother_<fleet>_0..7  the ship in pieces side by side, bow at +x
vx_mother_<fleet>.json  where things are, in world units from its centre
                        (y down): harbour (mouth, berth, half width), core,
                        lamps, engines

Built with titans.py's Big, at a coarser voxel (FINE) so the textures stay
inside the web build's limits.
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import voxlib as V  # noqa: E402
from titans import Big, PIECE, blotch, CON, RUS, VHA  # noqa: E402

FINE = 2.0
WU = V.VOXEL * FINE


def smooth(rng, shape, n, octaves=3):
    """Rolling 0..1 noise with lumps about n across."""
    out = np.zeros(shape)
    total = 0.0
    for k in range(octaves):
        c = max(2, n >> k)
        big = rng.random((shape[0] // c + 3, shape[1] // c + 3))
        i = np.arange(shape[0]) / c
        j = np.arange(shape[1]) / c
        a, b = i.astype(int), j.astype(int)
        u, v = (i - a)[:, None], (j - b)[None, :]
        u, v = u * u * (3 - 2 * u), v * v * (3 - 2 * v)
        q = (big[a][:, b] * (1 - u) * (1 - v) + big[a + 1][:, b] * u * (1 - v)
             + big[a][:, b + 1] * (1 - u) * v + big[a + 1][:, b + 1] * u * v)
        out += q * 0.5 ** k
        total += 0.5 ** k
    return out / total


class Mother(Big):
    fine = FINE
    wu = WU

    def __init__(self, seed, sz=112):
        super().__init__(PIECE * 8, 440, sz, seed)
        self.map = {"lamps": []}

    # ------------------------------------------------------------ shapes

    def raise_to(self, mask, z0, top, mat):
        """A solid whose roof follows a height field (domes, shells, rock)."""
        i, j = np.nonzero(mask)
        t = np.clip(np.broadcast_to(top, mask.shape)[i, j], 0, self.g.shape[2]).astype(int)
        z = np.arange(self.g.shape[2])[None, :]
        cols = self.g[i, j]
        cols[(z >= z0) & (z < t[:, None])] = V.M[mat]
        self.g[i, j] = cols

    def patches(self, mask, n, size, mats):
        """Patchwork plating: n plates of size (w0, w1, d0, d1) inside mask."""
        paint = np.zeros(mask.shape, np.uint8)
        i, j = np.nonzero(mask)
        for k in range(n):
            q = self.rng.integers(len(i))
            a, c = self.rng.integers(size[0], size[1]), self.rng.integers(size[2], size[3])
            paint[i[q]:i[q] + a, j[q]:j[q] + c] = V.M[mats[k % len(mats)]]
        h = self.h()
        i, j = np.nonzero(mask & (paint > 0) & (h > 0))
        self.g[i, j, h[i, j] - 1] = paint[i, j]

    def on_top(self, mask, mat, n=1):
        """Add n layers of a material on whatever stands there."""
        h = self.h()
        i, j = np.nonzero(mask & (h > 0) & (h + n <= self.g.shape[2]))
        for q in range(n):
            self.g[i, j, h[i, j] + q] = V.M[mat]

    def block(self, cx, cy, w, d, z0, z1, hull, trim, a=0.0):
        """A building; a turns it. Returns its footprint."""
        c, s = np.cos(a), np.sin(a)
        u = (self.x - cx) * c + (self.y - cy) * s
        v = -(self.x - cx) * s + (self.y - cy) * c
        m = (np.abs(u) < w / 2.0) & (np.abs(v) < d / 2.0)
        self.slab(m, z0, z1, hull, rim=trim)
        return m

    def town(self, mask, z0, step, tall, hulls, trims, lit, a=0.0, gap=3, skip=0.12):
        """Streets of buildings on a deck: tall(x, y) is how high they go."""
        x0, x1 = self.x[mask].min(), self.x[mask].max()
        y0, y1 = self.y[mask].min(), self.y[mask].max()
        inner = self.inset(mask, 2)
        cy = y0
        while cy < y1:
            d = int(self.rng.integers(step - 3, step + 4))
            cx = x0 - self.rng.uniform(0, step)
            while cx < x1:
                w = int(self.rng.integers(step - 3, step + 7))
                m = self.rect(cx, cx + w - gap, cy, cy + d - gap)
                if m.any() and inner[m].all() and self.rng.random() > skip:
                    k = int(self.rng.integers(len(hulls)))
                    t = max(3, tall(cx + w / 2.0, cy + d / 2.0) * self.rng.uniform(0.6, 1.15))
                    top = min(z0 + int(t), self.g.shape[2] - 4)
                    self.slab(m, z0, top, hulls[k], rim=trims[k % len(trims)])
                    # a roof: a smaller storey, a lit skylight or a tank
                    r = self.rect(cx + 2, cx + w - gap - 2, cy + 2, cy + d - gap - 2)
                    pick = self.rng.random()
                    if pick < 0.45:
                        self.slab(r, top, top + int(self.rng.integers(2, 6)), hulls[(k + 1) % len(hulls)], rim=trims[0])
                    elif pick < 0.62:
                        self.slab(r & (np.mod(self.x - cx, 3) < 1), top, top + 1, lit)
                    elif pick < 0.8:
                        self.slab(self.disc(cx + w / 2.0 - 1, cy + d / 2.0 - 1, 1.1), top, top + int(self.rng.integers(5, 12)), "steel2")
                cx += w
            cy += d

    def strip(self, pts, r, z0, z1, mat, **kw):
        """A band along a line of points."""
        d = self.along(pts)[0]
        return self.slab(d < r, z0, z1, mat, **kw)

    def along(self, pts):
        """Distance from a polyline, and how far along it (0..1)."""
        d = np.full(self.x.shape, 1e9)
        t = np.zeros(self.x.shape)
        n = len(pts) - 1
        for k in range(n):
            (ax, ay), (bx, by) = pts[k], pts[k + 1]
            dx, dy = bx - ax, by - ay
            u = np.clip(((self.x - ax) * dx + (self.y - ay) * dy) / max(1e-6, dx * dx + dy * dy), 0, 1)
            q = np.hypot(self.x - ax - u * dx, self.y - ay - u * dy)
            near = q < d
            d[near] = q[near]
            t[near] = (k + u[near]) / n
        return d, t

    @staticmethod
    def bend(a, c, b, n=40):
        t = np.linspace(0, 1, n)
        return [((1 - u) ** 2 * a[0] + 2 * u * (1 - u) * c[0] + u * u * b[0],
                 (1 - u) ** 2 * a[1] + 2 * u * (1 - u) * c[1] + u * u * b[1]) for u in t]

    def arch(self, x0, x1, y0, y1, z0, z1, thick, mat, rim, lit):
        """A square-shouldered gantry across the harbour, standing on z0."""
        m = self.rect(x0, x1, y0, y1)
        leg = m & ((self.y < y0 + thick) | (self.y > y1 - thick))
        self.slab(leg, z0, z1, mat)
        self.slab(m, z1 - 5, z1, mat, rim=rim)
        self.slab(m & (np.abs(self.x - (x0 + x1) / 2.0) < 0.8) & (np.mod(self.y, 6) < 3), z1, z1 + 1, lit)

    def pad(self, cx, cy, r, z, deck, mark, lit):
        """A landing pad: ring, cross marks and lamps."""
        d = np.hypot(self.x - cx, self.y - cy)
        a = np.arctan2(self.y - cy, self.x - cx)
        self.top((d < r), deck)
        self.top((d < r) & (d > r - 1.6), mark)
        self.top((d < r * 0.62) & (d > r * 0.62 - 1.2) & (np.mod(a * 4 / np.pi, 2) < 1), mark)
        self.top((np.abs(self.x - cx) < 1) & (np.abs(self.y - cy) < r * 0.25), mark)
        self.top((d < r + 1.6) & (d > r) & (np.mod(a * 6 / np.pi, 2) < 0.4), lit)

    # -------------------------------------------------------------- wear

    def grime(self, dirt, chip, amount=1.0):
        """Years of service: dirt that runs off edges and down the walls,
        paint chipped along them. Lit and dark things keep their colour."""
        keep = np.isin(self.g, [V.M[m] for m in ("empty",) + LIT])
        h = self.h()
        big = smooth(self.rng, h.shape, 46)
        fine = self.rng.random(h.shape)
        # on the flat it lies in smears along the hull, not as single specks
        smear = np.repeat(self.rng.random((h.shape[0] // 7 + 1, h.shape[1])), 7, axis=0)[:h.shape[0]]
        i, j = np.nonzero((h > 0) & (big > 0.55) & (smear < 0.13 * amount) & (fine < 0.8))
        ok = ~keep[i, j, h[i, j] - 1]
        self.g[i[ok], j[ok], h[i, j][ok] - 1] = V.M[dirt]
        # streaks down every wall: whole columns, longer where it is dirty
        long = (self.rng.random(h.shape) ** 3 * 16 * (0.35 + big)).astype(int)
        run = self.rng.random(h.shape) < 0.16 * amount
        for z in range(self.g.shape[2]):
            m = run & (h - z > 1) & (h - z < long + 1) & ~keep[:, :, z]
            self.g[m, z] = V.M[dirt]
        edge = np.zeros(h.shape, bool)
        edge[:, 1:] |= h[:, 1:] > h[:, :-1] + 1
        edge[:-1] |= h[:-1] > h[1:] + 1
        i, j = np.nonzero(edge & (fine > 1 - 0.13 * amount))
        ok = ~keep[i, j, h[i, j] - 1]
        self.g[i[ok], j[ok], h[i, j][ok] - 1] = V.M[chip]

    def soot(self, cx, cy, r):
        """Burnt plating round a vent or a drive."""
        m = (np.hypot(self.x - cx, (self.y - cy) * 1.4) < r * (0.5 + self.rng.random(self.x.shape) * 0.6)) & (self.rng.random(self.x.shape) < 0.6)
        self.top(m & ~self.lit_top(), "soot")

    def lit_top(self):
        h = self.h()
        i, j = np.nonzero(h)
        m = np.zeros(h.shape, bool)
        m[i, j] = np.isin(self.g[i, j, h[i, j] - 1], [V.M[k] for k in LIT])
        return m

    def write(self, name, harbour):
        """harbour: mouth and berth along x, its middle in y, half width, deck."""
        x0, x1, y, half, z = harbour
        w = self.wu
        out = dict(self.map, pieces=8, piece=round(PIECE * w, 1), length=round(self.g.shape[0] * w, 1), fine=FINE,
                   harbour={"mouth": [round(x0 * w, 1), round(-y * w, 1)], "berth": [round(x1 * w, 1), round(-y * w, 1)],
                            "half": round(half * w, 1), "deck": round(z * w, 1)})
        with open(os.path.join(V.OUT, name + ".json"), "w") as f:
            json.dump(out, f, indent=1)


LIT = ("teal_glow", "teal_glow_dim", "red_glow", "red_glow_dim", "green_glow", "green_glow_dim", "lamp_white", "lamp_amber", "window", "window_dim",
       "concord_ring", "vharr_ring", "rust_ring", "engine_hot", "ember", "furnace", "molten", "lamp_red", "glass")


# ------------------------------------------------------------------ Concord


def concord():
    """The Concord's: a white harbour city under way. Two long arms of
    unequal length hold an open harbour; behind it terraces of streets climb
    to a senate spire on one side and glass garden domes on the other."""
    b = Mother(21)
    x, y = b.x, b.y
    # outline: arms forward, broad shoulders, a tapered stern
    up = np.interp(x, [-440, -400, -300, -120, 40, 120, 300, 452], [58, 92, 134, 146, 128, 100, 86, 56])
    dn = np.interp(x, [-440, -400, -280, -100, 60, 150, 260, 352], [58, 96, 142, 158, 138, 104, 84, 60])
    hy = 0.0                                            # the harbour's middle
    hull = (x > -440) & (((y >= 0) & (y < up) & (x < 452 - np.abs(y - 66) * 0.9)) | ((y < 0) & (-y < dn) & (x < 352 - np.abs(-y - 66) * 0.9)))
    slip = (np.abs(y - hy) < 44) & (x > 34)
    hull &= ~(slip & (x > 300))
    b.slab(b.inset(hull, 7), 0, 6, "gunmetal2")
    b.slab(b.inset(hull, 3), 5, 13, "gunmetal", rim="steel2")
    b.slab(hull, 12, 30, "ivory", rim="gold")
    b.slab(hull & ~b.inset(hull, 1), 19, 21, "gold2")
    b.plates(b.inset(hull, 2), "ivory2", "steel", 27, 17)
    # the harbour: a sunk deck between the arms, open to space at the bow
    b.g[slip] = 0
    deck = (np.abs(y - hy) < 44) & (x > 34) & (x < 300)
    b.slab(b.inset(deck, 4), 0, 5, "gunmetal2")
    b.slab(deck, 4, 9, "gunmetal", top="hdeck2")
    b.plates(deck, "hdeck", "gunmetal2", 15, 15)
    for s in (1, -1):
        b.top(deck & (np.abs(y - hy - s * 40.5) < 0.9), "teal_glow_dim")
        b.top(deck & (np.abs(y - hy - s * 38) < 0.8) & (np.mod(x, 12) < 6), "gold")
        b.greeble(deck & ((y - hy) * s > 41), 60, ["gunmetal", "steel2", "ivory2"], "teal_glow", size=(2, 7), tall=5)
    b.top(deck & (x > 294), "gold")
    b.top(deck & (x > 294) & (np.mod(y + 200, 8) < 4), "hazard_k")
    b.top(deck & (np.abs(y - hy) < 0.8) & (np.mod(x, 14) < 8), "lamp_white")
    for px, r in ((250, 26), (184, 28), (112, 30)):
        b.pad(px, hy, r, 9, "hdeck2", "gold", "lamp_white")
    # the great hangar's mouth at the head of the harbour
    head = (np.abs(y - hy) < 62) & (x > -6) & (x < 40)
    b.slab(head, 28, 46, "ivory", rim="gold")
    b.slab(head & (x > 20), 28, 40, "ivory2", rim="gold")
    b.g[(np.abs(y - hy) < 38) & (x > 0) & (x < 41), 9:27] = 0
    b.g[(np.abs(y - hy) < 38) & (x > 0) & (x < 4), 9:27] = V.M["teal_glow_dim"]
    b.g[(np.abs(np.abs(y - hy) - 41) < 2.5) & (x > 34) & (x < 43), 5:44] = V.M["gold"]
    # its roof: a control gallery over the mouth, vents, a flag court
    b.block(14, hy + 14, 30, 62, 46, 54, "ivory2", "gold2")
    b.block(18, hy + 18, 18, 44, 54, 63, "ivory", "gold")
    b.slab(b.rect(26, 28, hy - 2, hy + 38), 57, 61, "teal_glow")
    b.greeble(head & (y < hy - 18) & (x < 20), 26, ["gunmetal", "steel2", "ivory2"], "teal_glow", size=(4, 11), tall=7)
    for k in range(5):
        b.slab(b.disc(30, hy - 54 + k * 9, 1.1), 40, 58, "gold2")
    # harbour gantries
    for ax, z in ((78, 50), (148, 46), (218, 42)):
        b.arch(ax - 5, ax + 5, hy - 50, hy + 50, 28, z, 9, "ivory", "gold", "teal_glow")
    # the arms' decks: a second tier, machinery, long docks
    for s, w, end in ((1, up, 400), (-1, dn, 300)):
        yy = y * s
        t = hull & (yy > 55) & (yy < w - 9) & (x > 30) & (x < end)
        b.slab(t, 30, 38, "ivory", rim="gold")
        b.plates(b.inset(t, 2), "ivory2", "steel", 21, 11)
        t2 = b.inset(t, 8) & (x < end - 60)
        b.greeble(t & ~t2 & b.inset(t, 1), 330, ["gunmetal", "steel2", "ivory2"], "teal_glow_dim", size=(2, 9), tall=4)
        b.slab(t2, 38, 45, "ivory2", rim="gold2")
        b.greeble(t2, 200, ["gunmetal", "steel2", "ivory"], "teal_glow", size=(2, 9), tall=6)
        b.greeble(hull & ~t & (yy > w - 9) & (x > 30), 260, ["gunmetal", "ivory2", "steel2"], "teal_glow_dim", size=(2, 7), tall=3)
    # prow blades on the arms, the long one reaching past the other
    for s, x0, x1, cy in ((1, 330, 474, 68), (-1, 240, 372, -68)):
        t = (x - x0) / float(x1 - x0)
        bl = (t > 0) & (t < 1) & (np.abs(y - cy) < 9 * np.clip(1 - t, 0, 1) ** 0.6 + 0.6)
        b.raise_to(bl, 14, 40 + 10 * np.clip(1 - t, 0, 1), "ivory")
        b.top(bl & (np.abs(y - cy) < 1), "teal_glow")
        b.top(bl & (np.abs(np.abs(y - cy) - 3.4) < 0.7), "gold")
    # the city: three terraces round the senate
    c1 = hull & (x < 6) & (x > -400) & b.inset(hull, 9)
    b.slab(c1, 30, 37, "ivory", rim="gold")
    b.plates(b.inset(c1, 2), "ivory2", "steel", 25, 15)
    sen = (-168.0, 56.0)
    ds = np.hypot(x - sen[0], (y - sen[1]) * 1.15)
    dome = (-96.0, -76.0)
    dome2 = (-216.0, -84.0)
    d1 = np.hypot(x - dome[0], y - dome[1])
    d2 = np.hypot(x - dome2[0], y - dome2[1])
    c2 = b.inset(c1, 8) & (x > -350)
    b.slab(c2, 37, 43, "ivory2", rim="gold2")
    road = (np.abs(y + 14) < 5) & (x < 0) & (x > -340)
    avenue = (np.abs(x - sen[0]) < 4) | (np.abs(x - y * 0.35 + 40) < 3.5)
    free = c2 & ~road & ~avenue & (ds > 47) & (d1 > 45) & (d2 > 34)
    tall = lambda px, py: 7 + 27 * np.exp(-(np.hypot(px - sen[0], (py - sen[1]) * 1.3) / 105.0) ** 2)
    b.town(free, 43, 14, tall, ["ivory", "ivory2", "ivory", "steel2", "ivory2"], ["gold2", "gold", "steel"], "teal_glow_dim", skip=0.04)
    b.top(road, "gunmetal")
    b.top(road & (np.abs(y + 14) < 0.8), "teal_glow")
    b.top(road & (np.abs(np.abs(y + 14) - 4) < 0.7) & (np.mod(x, 7) < 2), "lamp_white")
    b.town(c1 & ~c2 & (x < -20), 37, 11, lambda px, py: 5, ["gunmetal", "ivory2", "steel2"], ["steel"], "teal_glow_dim", gap=2)
    # garden domes: green inside, a ribbed glass roof half drawn back
    for (gx, gy), d, r in ((dome, d1, 40), (dome2, d2, 29)):
        b.slab(d < r + 3, 40, 52, "ivory", rim="gold")
        b.g[d < r - 1, 47:] = 0
        b.slab(d < r - 1, 44, 47, "ter_grass3")
        n = smooth(b.rng, x.shape, 12)
        b.top((d < r - 1) & (n > 0.52), "ter_grass1")
        b.top((d < r - 1) & (np.abs(n - 0.42) < 0.035), "ter_path")
        b.slab(np.hypot(x - gx - r * 0.2, (y - gy) * 1.3 - r * 0.15) < r * 0.22, 45, 47, "teal_glow_dim")
        for k in range(int(r * 1.7)):
            q, w = b.rng.uniform(0, 6.28), r * 0.86 * np.sqrt(b.rng.random())
            tx, ty = gx + np.cos(q) * w, gy + np.sin(q) * w
            if np.hypot(tx - gx - r * 0.2, (ty - gy) * 1.3 - r * 0.15) < r * 0.3:
                continue
            zt = int(b.rng.integers(5, 10))
            b.slab(b.disc(tx, ty, b.rng.uniform(1.6, 3.2)), 47 + zt // 2, 47 + zt, ["leaf1", "leaf2", "leaf3"][k % 3])
        roof = 47 + np.sqrt(np.clip(1 - (d / r) ** 2, 0, 1)) * r * 0.72
        ang = np.arctan2(y - gy, x - gx)
        ribs = (np.abs(np.mod(ang * 6 / np.pi, 1) - 0.5) * d < 2.0) | (np.abs(d - r * 0.55) < 1.0) | (d < 4)
        m = ribs & (d < r)
        i, j = np.nonzero(m)
        for q in range(2):
            b.g[i, j, np.clip(roof[i, j].astype(int) + q, 0, 111)] = V.M["gold" if q else "ivory"]
    # the senate: stacked rounds, buttress fins and a lit spire
    for r, z0, z1, mat in ((46, 37, 52, "ivory"), (38, 52, 60, "ivory2"), (29, 60, 72, "ivory"), (20, 72, 84, "ivory"), (12, 84, 95, "ivory2")):
        b.slab(ds < r, z0, z1, mat, rim="gold")
        b.slab((ds < r - 2) & (ds > r - 4), z1, z1 + 1, "teal_glow_dim")
    an = np.arctan2((y - sen[1]) * 1.15, x - sen[0])
    fins = np.abs(np.mod(an * 4 / np.pi + 0.5, 1) - 0.5) * ds < 2.2
    b.raise_to(fins & (ds < 45) & (ds > 11), 50, 98 - ds * 0.95, "gold")
    b.slab(ds < 5, 95, 106, "ivory", rim="gold")
    b.slab(ds < 2.5, 104, 111, "teal_glow")
    b.m.anchor("core", *sen)
    # bridge tower looking down the harbour, on the north shoulder
    for w, d, z0, z1 in ((44, 30, 37, 58), (36, 24, 58, 66), (28, 30, 66, 75)):
        b.block(-24, 88, w, d, z0, z1, "ivory", "gold")
    b.slab(b.rect(-11, -8, 74, 102), 68, 73, "teal_glow")
    for px, py, z in ((-34, 92, 96), (-28, 82, 88), (-18, 95, 84)):
        b.slab(b.disc(px, py, 1.2), 75, z, "steel2")
        b.slab(b.disc(px, py, 1.2), z, z + 1, "lamp_white")
    # swept vanes aft: a great one to port, a pair to starboard
    for s, root, ctrl, tip, r0 in ((1, (-200, 120), (-300, 214), (-452, 204), 30), (-1, (-150, 130), (-250, 218), (-400, 212), 27), (-1, (-300, 118), (-390, 176), (-462, 170), 20)):
        d, t = b.along([(p, q * s) for p, q in b.bend(root, ctrl, tip)])
        rad = r0 * (1 - t) ** 0.7 + 1
        b.slab(d < rad, 13, 24, "ivory", rim="gold")
        b.slab(d < rad * 0.6, 24, 28, "ivory2", rim="gold2")
        b.top((d < rad * 0.6) & (np.mod(t * 26, 1) < 0.12), "steel")
        b.slab((d < 1.2) & (t < 0.92), 28, 29, "teal_glow")
    # stern: three drive housings under one stepped cowl
    cowl = (x > -450) & (x < -352) & (np.abs(y) < np.interp(x, [-450, -400, -352], [82, 92, 104]))
    b.slab(cowl, 6, 30, "ivory2", rim="gold")
    b.slab(b.inset(cowl, 7) & (x < -368), 30, 38, "gunmetal", rim="gold2")
    b.greeble(b.inset(cowl, 9), 210, ["steel2", "gunmetal2", "ivory2", "gunmetal"], "teal_glow_dim", size=(2, 10), tall=6)
    for cy, w in ((0, 25), (56, 18), (-58, 19)):
        t = np.abs(y - cy) / w
        m = (x > -458) & (x < -376) & (t < 1)
        b.raise_to(m, 6, 26 + 24 * np.sqrt(np.clip(1 - t ** 2, 0, 1)), "ivory")
        b.top(m & (np.mod(x, 19) < 3), "gold2")
        b.top(m & (np.abs(y - cy) < 1.2) & (np.mod(x, 19) > 5), "teal_glow")
        b.top(m & (x < -446), "gunmetal")
    b.bells(-466, [(0, 25, 20), (56, 23, 15), (-58, 23, 15), (29, 11, 8), (-30, 11, 8)], "gunmetal", "concord_ring", "engine_hot")
    for gx, gy in ((420, 70), (330, 88), (190, 94), (60, 118), (300, -76), (170, -92), (70, -124), (-60, -148), (-150, 138), (-280, 128), (-250, -138)):
        b.gun(gx, gy, 6, CON, 0.7 * np.sign(gy))
    b.ports([8, 10, 15, 17, 23, 25, 27, 33, 35, 40, 42, 47, 49, 54, 57, 62, 65, 69, 77, 80, 88, 91], ("ivory", "ivory2"), "teal_glow", "window")
    b.grime("grime", "bare_metal", 0.55)
    for cy in (0, 56, -58):
        b.soot(-456, cy, 13)
    b.write("vx_mother_concord", (300, 112, hy, 44, 9))
    return b


# -------------------------------------------------------------------- Vharr


def vharr():
    """The Vharr's: a hive under a scaled shell. Scythes reach forward round
    a glowing maw you fly into, brood cells pock its back, spires crowd one
    shoulder and a plated tail trails behind."""
    b = Mother(33)
    x, y = b.x, b.y
    ay = np.abs(y)
    # the shell: a broad back rising to a ridge, higher to port
    w = np.interp(x, [-300, -250, -160, -40, 60, 130, 170], [30, 78, 134, 164, 148, 104, 66])
    w = w + 5 * np.sin(x / 11.0) * (ay > 40)
    body = (x > -300) & (x < 170) & (ay < w)
    f = np.clip(ay / np.maximum(w, 1), 0, 1)
    ridge = np.exp(-((y - 26) / 60.0) ** 2) * 12
    fall = np.clip((170 - x) / 90.0, 0.35, 1) * np.clip((x + 330) / 130.0, 0.3, 1)
    shell = 16 + (np.sqrt(np.clip(1 - f ** 2.2, 0, 1)) * 40 + ridge) * fall
    b.slab(b.inset(body, 9), 0, 6, "dark")
    b.slab(b.inset(body, 4), 5, 12, "gunmetal2")
    b.slab(body, 11, 17, "gunmetal2", rim="red_dark")
    b.raise_to(body, 16, shell, "red2")
    # overlapping scales in rows that follow the shell's curve
    row = np.floor(f * 8.5)
    along = x + f * f * 46 + (row % 2) * 13
    u = np.mod(along, 26) / 26.0
    vv = np.mod(f * 8.5, 1)
    lip = np.abs(vv - 0.5) * 0.55
    plate = body & (f < 0.97) & (u > 0.10 + lip) & (vv > 0.06) & (vv < 0.94)
    b.on_top(plate, "red", 1)
    b.on_top(plate & (u < 0.55 + lip), "red2", 1)
    b.on_top(plate & (u < 0.32 + lip), "red", 1)
    tone = (np.floor(along / 26) * 31 + row * 17) % 7
    b.top(plate & (tone == 2), "red_dark")
    b.top(plate & (tone == 5) & (u > 0.55), "red_dark")
    b.top(body & ~plate & (np.mod(x * 0.7 + y, 23) < 3), "red_glow_dim")
    # the maw: a cavern cut in from the bow, glowing down its throat
    maw = (np.abs(y) < 44) & (x > 6)
    b.g[maw & (x < 175), 9:44] = 0
    b.g[maw & (x > 118)] = 0
    floor = (np.abs(y) < 44) & (x > 0) & (x < 236 - (y / 11.0) ** 2)
    b.slab(floor, 3, 9, "gunmetal2", top="hdeck2")
    b.plates(floor, "gunmetal2", "dark", 13, 13)
    b.top(floor & (np.abs(np.abs(y) - 39) < 1.2), "red_glow")
    b.top(floor & (np.abs(y) < 0.9) & (np.mod(x, 12) < 6), "red_glow")
    b.g[(np.abs(y) < 38) & (x > 4) & (x < 9), 10:36] = V.M["red_glow_dim"]
    for px, r in ((190, 22), (136, 24)):
        b.pad(px, 0, r, 9, "gunmetal2", "red", "red_glow")
    # brow over the maw: thick lip with fangs hanging either side
    for k, (x0, hw, lift) in enumerate(((66, 78, 0), (92, 70, 4), (118, 60, 8))):
        u = (x - x0 + (y / 14.0) ** 2) / 34.0
        m = (u > 0) & (u < 1) & (ay < hw)
        b.raise_to(m, 40, 50 + lift + 13 * np.sqrt(np.clip(1 - (ay / hw) ** 2, 0, 1)) - 9 * np.clip(u, 0, 1) ** 2, "red2")
        b.top(m & (u > 0.86), "red_dark")
        b.top(m & (u < 0.8) & (np.mod(np.abs(y) + u * 5, 13) > 1.6), "red" if k != 1 else "red2")
        b.top(m & (u > 0.35) & (u < 0.55) & (np.mod(np.abs(y), 13) > 6) & (np.mod(np.abs(y), 13) < 8), "red_glow")
    for fy in (-52, -47, 47, 52, 58, -58):
        t = (x - 118) / 46.0
        m = (t > 0) & (t < 1) & (np.abs(y - fy + t * 6 * np.sign(fy)) < 4.4 * (1 - t) + 0.5)
        b.raise_to(m, 12, 42 - 16 * np.clip(t, 0, 1), "red")
    # throat ribs over the harbour deck
    for rx in (150, 178, 206):
        for s in (1, -1):
            t = np.clip((44 - y * s) / 26.0, 0, 1)
            m = (np.abs(x - rx + t * 8) < 3.4 - t * 2.2) & (y * s < 52) & (y * s > 19)
            b.raise_to(m, 8, 46 - 6 * t, "red2")
            b.g[m & (y * s < 40), 8:36] = 0
            b.top(m & (np.abs(x - rx + t * 8) < 0.9), "red_glow_dim")
    # scythes: three to port, two and a snapped stump to starboard
    claws = [((60, 118), (210, 232), (452, 74), 30, 26, 1.0), ((120, 78), (238, 128), (356, 62), 19, 22, 1.0), ((-70, 146), (-40, 238), (128, 208), 22, 20, 1.0),
             ((60, -118), (230, -236), (418, -88), 30, 26, 1.0), ((-80, -146), (-70, -236), (96, -210), 22, 20, 1.0), ((120, -78), (236, -132), (352, -64), 19, 22, 0.52)]
    for root, ctrl, tip, r0, z0, cut in claws:
        d, t = b.along(b.bend(root, ctrl, tip, 60))
        ok = t < cut
        rad = r0 * (1 - t) ** 0.72 + 1.0
        q = np.clip(d / rad, 0, 1)
        zt = (z0 - 10 * t).astype(int)
        m = ok & (d < rad)
        b.raise_to(m, 8, zt + 14 * np.sqrt(1 - q ** 2) * (1 - 0.5 * t), "red2")
        seg = np.mod(t * 15, 1)
        b.on_top(m & (seg > 0.16) & (q < 0.85), "red", 1)
        b.on_top(m & (seg > 0.16) & (seg < 0.6) & (q < 0.6), "red2", 1)
        b.top(m & (seg <= 0.16), "red_dark")
        b.top(m & (d < 1.5) & (seg > 0.3), "red_glow_dim")
        b.top(m & (d < 0.8) & (seg > 0.45) & (seg < 0.85), "red_glow")
        if cut < 1:
            b.top(m & (t > cut - 0.05), "ember")
            b.top(m & (t > cut - 0.02), "gunmetal2")
        elif r0 > 25:
            # a blade edge along the inside of the big pair
            b.top(m & (q > 0.8) & (t > 0.35), "bare_metal")
    # brood cells: a comb of lit launch pits on the starboard back
    h = b.h()
    for k in range(-5, 6):
        for l in range(-3, 4):
            cx, cy = -70 + k * 19 + (l % 2) * 9.5, -82 + l * 16.5
            if np.hypot((cx + 70) / 1.75, cy + 82) > 52:
                continue
            dx, dy = np.abs(x - cx), np.abs(y - cy)
            hexa = np.maximum(dx * 0.87 + dy * 0.5, dy)
            pit = hexa < 6.4
            z = int(h[pit].mean())
            b.slab(hexa < 9.0, max(12, z - 9), z + 3, "gunmetal2", rim="red_dark")
            b.g[pit, z - 7:] = 0
            b.top(pit, "red_glow_dim" if (k * 5 + l * 3) % 4 else "dark")
            b.top(pit & (hexa < 3), "red_glow" if (k * 5 + l * 3) % 4 else "gunmetal2")
    # the hive: raked spires crowding the port shoulder round the throne
    gx, gy, gz = b.m._grid()
    spires = [(-96, 62, 24, 111, 0.30), (-60, 84, 15, 92, 0.25), (-130, 88, 16, 96, 0.4), (-72, 38, 14, 90, 0.35), (-128, 40, 15, 86, 0.45), (-30, 62, 12, 80, 0.2),
              (-164, 62, 13, 80, 0.5), (-28, 98, 10, 66, 0.2), (-98, 112, 11, 74, 0.35), (-170, 96, 9, 66, 0.5), (-4, 74, 8, 64, 0.2)]
    for cx, cy, r, top, lean in spires:
        z0 = int(h[b.disc(cx, cy, 4)].mean()) - 8
        for z in range(z0, top):
            t = (z - z0) / float(top - z0)
            rr = r * (1 - t) ** 0.8 * (1 + 0.10 * (z % 7 < 2)) + 0.7
            d = np.hypot(x - cx + t * t * r * lean * 3, y - cy)
            m = d < rr
            b.g[m, z] = V.M["red_dark" if z % 7 < 2 else ("red2" if z % 14 < 8 else "red")]
            if z % 7 == 4 and r > 8:
                an = np.arctan2(y - cy, x - cx)
                b.g[m & (d > rr - 1.2) & (np.mod(an * 9 / np.pi, 1) < 0.45), z] = V.M["red_glow"]
        b.slab(b.disc(cx, cy, r + 4) & ~b.disc(cx, cy, r), z0, z0 + 11, "gunmetal2", rim="red_dark")
    b.m.anchor("core", -96, 62)
    # molten seams down the back
    for pts in ([(80, 58), (20, 34), (-60, 14), (-150, 10), (-270, 0)], [(60, -44), (30, -26), (-40, -16)], [(-150, 10), (-190, 60), (-216, 78)], [(-170, 8), (-206, -52), (-222, -70)]):
        d, t = b.along(pts)
        b.top((d < 3.6) & body, "dark")
        b.top((d < 1.9) & body, "red_glow_dim")
        b.top((d < 1.0) & body & (np.mod(t * 40, 1) < 0.6), "red_glow")
    # the tail: armoured rings tapering to a hooked blade, drives beside it
    for k in range(9):
        x0 = -286 - k * 18
        r = 36 - k * 2.6
        yy = y - 0.035 * (x + 286) * (k / 3.0)
        m = (x < x0 + 14) & (x > x0 - 8) & (np.abs(yy) < r)
        b.raise_to(m, 8, 16 + np.sqrt(np.clip(1 - (yy / r) ** 2, 0, 1)) * (32 - k * 2), "red2" if k % 2 else "red")
        b.top(m & (x > x0 + 11), "red_dark")
        b.top(m & (np.abs(yy) < 1.0) & (x < x0 + 6), "red_glow")
        for s in (1, -1):
            t = (yy * s - r + 4) / (22 - k)
            sp = (t > 0) & (t < 1) & (np.abs(x - x0 - 2 + t * 16) < 5 * (1 - t) + 0.6)
            b.raise_to(sp, 12, 26 - 8 * np.clip(t, 0, 1), "red")
    for s in (1, -1):
        for cy, x0, wd in ((78, -330, 40), (124, -286, 30)):
            # a pod that swells aft and sinks into the shell at its front
            u = np.clip((x - x0) / 170.0, 0, 1)
            r = (wd / 2.0 + 5) * np.interp(u, [0, 0.12, 0.45, 1], [0.8, 1, 0.9, 0.35])
            cc = cy - u * 26
            q = np.abs(y * s - cc) / r
            m = (x > x0) & (x < x0 + 170) & (q < 1)
            zt = 17 + 27 * np.sqrt(np.clip(1 - q ** 2, 0, 1)) * np.interp(u, [0, 0.3, 1], [0.9, 1, 0.7])
            m &= zt > b.h()
            b.raise_to(m, 7, zt, "gunmetal2")
            seg = np.mod(u * 9 + q * 0.6, 1)
            b.on_top(m & (seg > 0.22) & (u > 0.06), "red", 1)
            b.on_top(m & (seg > 0.22) & (seg < 0.6) & (u > 0.06), "red2", 1)
            b.top(m & (seg <= 0.22), "red_dark")
            b.top(m & (np.abs(y * s - cc) < 1.0) & (seg > 0.4), "red_glow")
    b.bells(-342, [(78, 22, 17), (-78, 22, 17)], "gunmetal2", "vharr_ring", "red_glow")
    b.bells(-298, [(124, 20, 12), (-124, 20, 12)], "gunmetal2", "vharr_ring", "red_glow")
    for px, py in ((60, 100), (20, 128), (-190, 104), (60, -100), (-190, -100), (-230, 44), (-220, -40), (18, -140)):
        b.gun(px, py, 6, VHA, 0.6 * np.sign(py))
    b.ports([13, 19, 23], ("gunmetal2", "red_dark"), "red_glow", "red_glow_dim", every=4)
    b.grime("dark", "bare_metal", 0.5)
    for cy in (78, -78):
        b.soot(-320, cy, 28)
    b.write("vx_mother_vharr", (232, 136, 0, 38, 9))
    return b


# --------------------------------------------------------------- Rustbanner


def rust():
    """The Clans': a town welded onto anything that would fly. An armoured
    asteroid for a ram, three old hulls lashed side by side behind it, a
    foundry, a shanty town, and an open dry dock down one flank."""
    b = Mother(47)
    x, y = b.x, b.y
    # hull 1, the spine: a long ore barge
    spine = (x > -430) & (x < 250) & (y > -52) & (y < 58)
    # hull 2, to port: a shorter freighter stacked with containers
    port = (x > -330) & (x < 160) & (y > 62) & (y < 150) & ~((x > 110) & (y - 62 > (160 - x) * 1.76)) & ~((x < -300) & (y > 130))
    ties = np.zeros(x.shape, bool)
    for tx in (-290, -210, -120, -40, 50, 120):
        ties |= b.rect(tx, tx + 16, 50, 72)
    b.slab(ties, 6, 30, "opt_iron", rim="hazard_k")
    for m, hullc, topc in ((spine, "olive2", "olive"), (port, "rusty", "ochre2")):
        b.slab(b.inset(m, 6), 0, 6, "gunmetal2")
        b.slab(b.inset(m, 2), 5, 12, "gunmetal")
        b.slab(m, 11, 30, hullc, top=topc, rim="hazard_k")
        b.patches(b.inset(m, 2), 520, (8, 32, 6, 18), ["olive", "rusty", "ochre2", "gunmetal", "olive2", "rust_streak", "opt_iron", "steel2"])
    # ram: a captured asteroid, plated, drilled and chained on
    c = (330.0, 26.0)
    n = smooth(b.rng, x.shape, 44, 4)
    a = np.arctan2(y - c[1], x - c[0])
    rr = 118 + 16 * np.sin(a * 3 + 1.0) + 9 * np.sin(a * 7 + 2.2) + (n - 0.5) * 34
    d = np.hypot((x - c[0]) * 0.98, y - c[1]) / rr
    rock = (d < 1) & (x < 470)
    top = 10 + np.sqrt(np.clip(1 - d ** 2, 0, 1)) * 66 + (n - 0.5) * 34
    b.raise_to(rock & (d < 0.93), 2, np.minimum(top, 30), "rock3")
    b.raise_to(rock, 9, np.maximum(top, 14), "rock2")
    n2 = smooth(b.rng, x.shape, 16, 3)
    b.top(rock & (n2 > 0.55), "rock4")
    b.top(rock & (n2 < 0.40), "rock3")
    b.top(rock & (n2 < 0.30), "rock1")
    for k in range(13):                                  # craters
        q, w = b.rng.uniform(0, 6.28), 100 * np.sqrt(b.rng.random())
        cx, cy, r = c[0] + np.cos(q) * w, c[1] + np.sin(q) * w, b.rng.uniform(5, 13)
        dd = np.hypot(x - cx, y - cy)
        h = b.h()
        i, j = np.nonzero((dd < r) & rock)
        dig = (5 * (1 - (dd[i, j] / r) ** 2)).astype(int)
        for z in range(1, 6):
            on = dig >= z
            b.g[i[on], j[on], np.maximum(h[i, j][on] - z, 0)] = 0
        b.top((dd < r) & rock, "rock3")
        b.top((np.abs(dd - r) < 1.2) & rock, "rock4")
    # ram plates over its brow, bolted in overlapping sheets
    for k, ang in enumerate(np.linspace(-1.05, 1.0, 9)):
        px, py = c[0] + np.cos(ang) * 98, c[1] + np.sin(ang) * 104
        ca, sa = np.cos(ang), np.sin(ang)
        u, v = (x - px) * ca + (y - py) * sa, -(x - px) * sa + (y - py) * ca
        m = (np.abs(u) < 25) & (np.abs(v) < 14.5) & (x < 474)
        z = 34 + (k % 2) * 4
        b.raise_to(m, 6, z + 6 - u * 0.5, ["opt_iron", "rusty", "ochre2", "gunmetal"][k % 4])
        b.top(m & ((np.abs(np.abs(v) - 12) < 1) & (np.mod(u, 6) < 2)), "bare_metal")
        b.top(m & (u > 20), "hazard")
        b.top(m & (u > 20) & (np.mod(v, 7) < 3.5), "hazard_k")
    # mine workings: lit adits, rails and a head-frame on the rock
    for cx, cy, r in ((286, 62, 8), (352, 8, 9), (330, 84, 7), (300, -26, 7)):
        z = int(b.h()[b.disc(cx, cy, r)].mean())
        b.slab(b.disc(cx, cy, r + 3), z - 8, z + 4, "opt_iron", rim="hazard")
        b.g[b.disc(cx, cy, r), z - 6:] = 0
        b.top(b.disc(cx, cy, r), "ember")
        b.top(b.disc(cx, cy, r * 0.5), "furnace")
    for pts in ([(286, 62), (316, 46), (352, 8)], [(330, 84), (316, 46), (268, 20), (240, 10)], [(300, -26), (280, 0), (240, 10)]):
        dd, t = b.along(pts)
        b.on_top((dd < 3) & rock & ~b.lit_top(), "opt_iron", 1)
        b.top((dd < 0.8) & rock & ~b.lit_top(), "ochre")
    # chains from rock to hulls
    for y0, y1 in ((-46, -58), (-20, -22), (30, 34), (90, 110), (54, 70)):
        dd, t = b.along([(196, y0), (274, y1)])
        lk = np.mod(t * 9, 1)
        b.g[(dd < np.where(lk < 0.55, 4.6, 2.2)), 30:36] = V.M["opt_iron"]
        b.top((dd < 1.4) & (lk < 0.55), "bare_metal")
    # the spine's upper deck: the foundry aft, the town amidships
    up = b.inset(spine, 7) & (x < 188)
    b.slab(up, 30, 38, "olive2", top="opt_iron", rim="ochre2")
    b.greeble(spine & ~up & (x < 250), 420, ["gunmetal", "rusty", "opt_iron", "ochre2"], "green_glow_dim", size=(2, 9), tall=6)
    b.patches(b.inset(up, 1), 420, (5, 26, 4, 13), ["gunmetal", "rusty", "olive2", "opt_iron2", "grime", "rust_streak", "ochre2"])
    main = (np.abs(y - 2) < 4) & (x > -210) & (x < 190)
    town = up & (x > -206) & (x < 176) & ~main
    b.town(town, 38, 12, lambda px, py: 8 + 26 * np.exp(-((px + 60) / 80.0) ** 2 - ((py - 28) / 34.0) ** 2) + 5 * np.sin(px * 0.2) ** 2,
           ["rusty", "olive", "ochre2", "opt_iron", "olive2", "rust_streak", "red2", "teal2"], ["ochre", "hazard_k", "steel2", "ochre2"], "lamp_amber", gap=2, skip=0.08)
    b.top(main, "ter_dirt2")
    b.top(main & (np.abs(np.abs(y - 2) - 3.4) < 0.7) & (np.mod(x, 9) < 2), "lamp_amber")
    for k, lx in enumerate(range(-196, 176, 17)):        # washing lines and awnings over the street
        b.slab(b.rect(lx, lx + 5, -5, 9), 47 + k % 3 * 2, 48 + k % 3 * 2, ["banner", "red2", "ochre", "rusty"][k % 4])
    # the big hall, with its banner mast
    for w, dp, z0, z1, m in ((56, 34, 38, 62, "olive2"), (46, 28, 62, 72, "rusty"), (30, 20, 72, 82, "olive2")):
        b.block(-58, 32, w, dp, z0, z1, m, "ochre")
    b.slab(b.disc(-66, 34, 1.8), 82, 111, "steel2")
    b.g[(np.abs(y - 34) < 1.0) & (x < -66) & (x > -104), 92:109] = V.M["banner"]
    b.g[(np.abs(y - 34) < 1.0) & (x < -80) & (x > -90), 97:104] = V.M["stencil"]
    b.m.anchor("core", -58, 32)
    # foundry: casting floor, crucible, chimneys
    fd = up & (x < -214)
    b.slab(b.inset(fd, 2) & (x > -392), 38, 46, "opt_iron", rim="hazard")
    b.patches(b.inset(fd, 4) & (x > -388), 150, (5, 24, 4, 13), ["gunmetal", "rusty", "opt_iron2", "grime", "rust_streak", "hazard_k"])
    pour = np.hypot(x + 300, (y - 4))
    b.g[pour < 24, 36:] = 0
    b.slab((pour < 27) & (pour > 21), 38, 56, "gunmetal", top="hazard")
    b.top((pour < 27) & (pour > 21) & (np.mod(np.arctan2(y - 4, x + 300) * 10 / np.pi, 2) < 1), "hazard_k")
    b.slab(pour < 21, 36, 44, "ember")
    b.top((pour < 21) & (smooth(b.rng, x.shape, 10) > 0.5), "furnace")
    for pts in ([(-276, 4), (-250, 4), (-236, -30)], [(-300, -18), (-300, -44)], [(-322, 4), (-370, 4), (-384, 30)]):
        dd, t = b.along(pts)
        b.slab((dd < 4) & fd, 44, 48, "gunmetal")
        b.g[(dd < 2.6) & fd, 46:] = 0
        b.top((dd < 2.6) & fd, "ember")
        b.top((dd < 1.1) & fd & (np.mod(t * 17, 1) < 0.7), "furnace")
    for cx, cy, r, z in ((-346, 36, 10, 106), (-372, 34, 8, 92), (-322, 40, 7, 88), (-350, -34, 9, 98), (-384, -30, 7, 80), (-256, 38, 6, 78), (-250, -38, 5, 70)):
        b.slab(b.disc(cx, cy, r + 3), 38, 52, "gunmetal", rim="ochre2")
        b.slab(b.disc(cx, cy, r), 38, z, "rusty")
        for q in range(58, z, 11):
            b.g[b.disc(cx, cy, r + 0.9), q:q + 2] = V.M["ochre2"]
        b.slab(b.disc(cx, cy, r + 1.2) & ~b.disc(cx, cy, r - 2.4), z - 3, z + 1, "hazard_k")
        b.g[b.disc(cx, cy, r - 2.4), z - 7:] = 0
        b.slab(b.disc(cx, cy, r - 2.4), z - 9, z - 7, "ember", top="furnace")
    # hull 2: container stacks in rows, its own old bridge at the bow
    cols = ["red2", "ochre", "teal2", "olive", "steel2", "banner", "rusty", "blue2", "ochre2"]
    for i, cx in enumerate(range(-290, 60, 30)):
        for j, cy in enumerate(range(72, 142, 11)):
            hi = int(b.rng.integers(0, 5)) if b.rng.random() > 0.1 else 0
            for k in range(hi):
                m = b.rect(cx, cx + 27, cy, cy + 9)
                b.slab(m, 30 + k * 8, 37 + k * 8, cols[int(b.rng.integers(len(cols)))])
                b.top(m & (np.mod(x - cx, 4) < 1), "hazard_k")
    for w, dp, z0, z1, m in ((44, 50, 30, 48, "rusty"), (34, 42, 48, 58, "olive2"), (24, 34, 58, 66, "rusty")):
        b.block(88, 98, w, dp, z0, z1, m, "ochre")
    b.slab(b.rect(99, 101, 84, 112), 59, 64, "lamp_amber")
    # gantry crane straddling the stacks
    for cx in (-176, 6):
        b.arch(cx - 5, cx + 5, 62, 152, 28, 84, 6, "ochre", "hazard_k", "lamp_amber")
        b.slab(b.rect(cx - 9, cx + 9, 96, 112), 76, 88, "opt_iron", rim="ochre")
        b.slab(b.rect(cx - 0.8, cx + 0.8, 103, 105), 62, 76, "dark")
    # the dry dock to starboard: your way in, open to space at the bow end
    dy = -112.0
    dock = (x > -330) & (x < 206) & (y < -56) & (y > -168)
    b.slab(b.inset(dock, 5), 0, 4, "gunmetal2")
    b.slab(dock, 3, 9, "gunmetal", top="hdeck2")
    b.plates(dock, "hdeck2", "gunmetal2", 17, 13)
    b.patches(b.inset(dock, 2), 150, (6, 22, 5, 13), ["rusty", "opt_iron", "hdeck3", "rust_streak", "ochre2"])
    wall = dock & (y < -156)
    b.slab(wall, 9, 24, "olive2", top="rusty", rim="hazard_k")
    b.greeble(wall, 170, ["rusty", "gunmetal", "ochre2"], "green_glow_dim", size=(3, 10), tall=7)
    b.top(dock & (x > 200), "hazard")
    b.top(dock & (x > 200) & (np.mod(y + 300, 8) < 4), "hazard_k")
    b.top(dock & (np.abs(y - dy + 0) < 0.8) & (x > -60) & (np.mod(x, 14) < 8), "lamp_white")
    for px, r in ((160, 30), (84, 32), (4, 32)):
        b.pad(px, dy, r, 9, "opt_iron", "hazard", "green_glow")
    # a ship on the slip: keel, ribs and the first plates
    for k in range(17):
        rx = -314 + k * 13
        w = 34 * np.sin(np.pi * np.clip((k + 1.5) / 18.5, 0, 1)) ** 0.6
        m = (np.abs(x - rx) < 1.8) & (np.abs(y - dy) < w)
        zt = 14 + 26 * (np.abs(y - dy) / max(w, 1)) ** 2.4
        b.raise_to(m, 9, zt + 4, "ochre")
        b.g[m & (np.abs(y - dy) < w - 6), 9:11] = 0
    b.slab((np.abs(y - dy) < 3) & (x > -318) & (x < -100), 10, 18, "opt_iron", top="ochre2")
    sk = np.abs(y - dy) / np.maximum(34 * np.sin(np.pi * np.clip((x + 334) / 240.0, 0.001, 1)) ** 0.6, 1)
    skin = (sk > 0.72) & (sk < 1.0) & (x > -316) & (x < -196)
    b.raise_to(skin, 12, 36, "steel2")
    b.top(skin & (np.mod(x, 13) < 1), "gunmetal")
    b.top(skin & (x > -200), "furnace")
    # jib cranes over it, and tunnel mouths into the spine
    for cx, reach in ((-268, 70), (-150, 84), (52, 58)):
        b.slab(b.rect(cx - 6, cx + 6, -66, -54), 28, 74, "ochre2", rim="hazard_k")
        jib = b.rect(cx - 3, cx + 3, -60 - reach, -50)
        b.slab(jib, 72, 77, "ochre", rim="hazard_k")
        b.g[jib & (np.mod(y, 9) < 4) & (np.abs(x - cx) < 2), 73:77] = 0
        b.slab(b.rect(cx - 0.8, cx + 0.8, -58 - reach, -56 - reach), 40, 72, "dark")
        b.slab(b.rect(cx - 5, cx + 5, -62 - reach, -52 - reach), 34, 40, "red2", top="hazard_k")
    for tx in (-84, 4, 92, 164):
        b.g[b.rect(tx - 15, tx + 15, -58, -46), 9:27] = 0
        b.g[b.rect(tx - 15, tx + 15, -48, -45), 9:27] = V.M["window_dim"]
        b.g[b.rect(tx - 18, tx - 15, -58, -46), 9:30] = V.M["hazard"]
        b.g[b.rect(tx + 15, tx + 18, -58, -46), 9:30] = V.M["hazard"]
    # draped clan banners on the outer walls
    for bx, by, z0, z1, cloth in ((-250, -168.5, 7, 24, "banner"), (-40, -168.5, 7, 24, "red2"), (120, -168.5, 7, 24, "banner"), (-186, -53, 12, 38, "red2"), (130, -53, 12, 38, "banner")):
        b.g[(np.abs(x - bx) < 11) & (np.abs(y - by) < 1.3), z0:z1] = V.M[cloth]
        b.g[(np.abs(x - bx) < 4) & (np.abs(y - by) < 1.3), z0 + 6:z1 - 6] = V.M["stencil"]
    # drives: no two alike
    for cy, w, x0 in ((6, 96, -446), (106, 70, -352)):
        b.slab(b.rect(x0, x0 + 40, cy - w / 2.0, cy + w / 2.0), 6, 40, "opt_iron", rim="hazard")
        b.greeble(b.rect(x0 + 2, x0 + 38, cy - w / 2.0 + 2, cy + w / 2.0 - 2), 60, ["rusty", "gunmetal", "copper"], "green_glow_dim", size=(3, 9), tall=6)
    b.bells(-460, [(28, 23, 20), (-20, 22, 17), (-44, 12, 7)], "hazard_k", "rust_ring", "green_glow")
    b.bells(-366, [(90, 22, 13), (122, 21, 14)], "hazard_k", "rust_ring", "green_glow")
    b.bells(-344, [(-94, 6, 6), (-130, 6, 6)], "hazard_k", "rust_ring", "green_glow")
    for px, py in ((232, 40), (226, -34), (390, 70), (404, 0), (350, 118), (330, -58), (-300, 142), (140, 76), (-20, -162), (-200, -162), (180, -162)):
        b.gun(px, py, 7, RUS, 0.7 * np.sign(py - 10))
    b.ports([8, 14, 17, 21, 25, 33, 36, 42, 45, 50, 54, 58, 65, 69, 76], ("olive2", "rusty", "olive", "ochre2", "rust_streak"), "lamp_amber", "window_dim", every=4)
    b.grime("rust_streak", "bare_metal", 0.8)
    for cx, cy in ((-436, 6), (-344, 106), (-300, 4)):
        b.soot(cx, cy, 40)
    b.write("vx_mother_rust", (206, 84, dy, 44, 9))
    return b


if __name__ == "__main__":
    for f in sys.argv[1:] or ["concord", "vharr", "rust"]:
        {"concord": concord, "vharr": vharr, "rust": rust}[f]().export("vx_mother_" + f)
